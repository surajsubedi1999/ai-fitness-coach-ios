from django.contrib.auth import get_user_model
from rest_framework.authtoken.models import Token
from rest_framework.test import APITestCase

from .models import AIChatMessage


class AccountBoundaryTests(APITestCase):
    chat = '/api/coach/chat/'

    def setUp(self):
        self.owner = get_user_model().objects.create_user(username='owner')
        self.other = get_user_model().objects.create_user(username='other')
        token = Token.objects.create(user=self.owner)
        self.client.credentials(HTTP_AUTHORIZATION=f'Token {token.key}')

    def test_private_api_responses_are_not_cacheable(self):
        for path in ('/api/auth/me/', self.chat, '/api/workouts/'):
            with self.subTest(path=path):
                response = self.client.get(path)
                self.assertEqual(response.status_code, 200)
                directives = response.get('Cache-Control', '').split(', ')
                self.assertIn('private', directives)
                self.assertIn('no-store', directives)
        self.client.credentials()
        denied = self.client.get(self.chat)
        self.assertIn(denied.status_code, (401, 403))
        self.assertIn('no-store', denied.get('Cache-Control', ''))

    def test_private_collections_require_login(self):
        from .urls import router
        self.client.credentials()
        for prefix, _, _ in router.registry:
            with self.subTest(prefix=prefix):
                self.assertIn(self.client.get(f'/api/{prefix}/').status_code, (401, 403))

    def test_register_login_restore(self):
        self.client.credentials()
        body = {'username': 'test_runner', 'password': 'test-only-90210-pass', 'email': 'test@example.invalid'}
        created = self.client.post('/api/auth/register/', body, format='json')
        self.assertEqual(created.status_code, 201)
        body.pop('email')
        login = self.client.post('/api/auth/login/', body, format='json')
        self.assertEqual(login.status_code, 200)
        self.client.credentials(HTTP_AUTHORIZATION='Token ' + login.data['token'])
        self.assertNotEqual(created.data['token'], login.data['token'])
        self.assertEqual(self.client.get('/api/auth/me/').data['token'], login.data['token'])
        payload = {'name': 'Timed session', 'duration_minutes': 2, 'duration_seconds': 103}
        self.assertEqual(self.client.post('/api/workouts/', payload, format='json').status_code, 201)
        self.assertEqual(self.client.post('/api/auth/logout/').status_code, 200)
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 401)
        self.client.credentials(HTTP_AUTHORIZATION='Token ' + created.data['token'])
        self.assertEqual(self.client.get('/api/auth/me/').data['user']['id'], created.data['user']['id'])
        self.assertEqual(self.client.get('/api/workouts/').data['results'][0]['duration_seconds'], 103)

    def test_history_only_includes_current_account(self):
        for user, text in [(self.owner, 'mine'), (self.other, 'theirs')]:
            AIChatMessage.objects.create(user=user, role='user', content=text)
        response = self.client.get(self.chat)
        self.assertEqual(response.status_code, 200)
        self.assertEqual([m['content'] for m in response.data['messages']], ['mine'])

    def test_unavailable_coach_preserves_question_without_inventing_reply(self):
        from unittest.mock import patch
        with patch('fitness.views_coach.call_ollama_text', return_value={'error': 'offline'}):
            response = self.client.post(self.chat, {'message': 'Explain recovery'}, format='json')
        self.assertEqual(response.status_code, 503)
        self.assertEqual(list(AIChatMessage.objects.filter(user=self.owner).values_list('role', 'content')),
                         [('user', 'Explain recovery')])

    def test_remote_inference_is_blocked_before_network(self):
        from unittest.mock import patch
        from .services import ollama
        with patch.object(ollama, 'OLLAMA_HOST', 'https://remote.example.invalid'), patch('requests.Session.post') as post:
            for operation in (ollama.call_ollama, ollama.call_ollama_text):
                self.assertTrue(operation('synthetic test')['error'])
            post.assert_not_called()

    def test_safety_redirect_without_processing(self):
        from unittest.mock import patch
        with patch('fitness.views_coach.call_ollama_text') as model:
            for message in ('chest pain', 'help me crash diet'):
                self.assertEqual(self.client.post(self.chat, {'message': message}, format='json').status_code, 400)
            model.assert_not_called()
        self.assertFalse(AIChatMessage.objects.exists())

    def test_template_respects_exclusions_and_owner(self):
        from unittest.mock import patch
        from .models import WorkoutPlan
        path = '/api/workout-plans/generate/'
        with patch('fitness.views_workouts.call_ollama', return_value={'error': 'offline'}):
            self.assertEqual(self.client.post(path, {'duration': -1}, format='json').status_code, 400)
            result = self.client.post(path, {'duration': 10, 'avoid': ['Squats']}, format='json')
        self.assertEqual(result.status_code, 200)
        self.assertTrue(result.data['fallback'])
        plan = WorkoutPlan.objects.get(user=self.owner)
        self.assertTrue(plan.exercises_json)
        for item in plan.exercises_json:
            self.assertNotIn('Squat', item['exercise'])
            self.assertEqual(item['sets'], 1)
        self.client.force_authenticate(user=self.other)
        self.assertEqual(self.client.get(f'/api/workout-plans/{plan.pk}/').status_code, 404)

    def test_bad_history_limits_are_rejected(self):
        for limit in ['invalid', '-1', '0', '101']:
            with self.subTest(limit=limit):
                self.assertEqual(self.client.get(self.chat, {'limit': limit}).status_code, 400)

    def test_delete_requires_password_and_only_removes_owner(self):
        from .models import Workout
        self.owner.set_password('test-only-passphrase')
        self.owner.save()
        for user in [self.owner, self.other]:
            AIChatMessage.objects.create(user=user, role='user', content='test')
            Workout.objects.create(user=user, name='Walk', duration_minutes=15)
        path = '/api/auth/me/'
        self.assertEqual(self.client.delete(path, {'password': 'wrong'}, format='json').status_code, 400)
        self.assertEqual(Workout.objects.count(), 2)
        self.assertEqual(self.client.delete(path, {'password': 'test-only-passphrase'}, format='json').status_code, 200)
        for model in (Workout, AIChatMessage):
            self.assertEqual(list(model.objects.values_list('user_id', flat=True)), [self.other.pk])
        self.assertFalse(Token.objects.filter(user_id=self.owner.pk).exists())
        self.assertIn(self.client.get(path).status_code, [401, 403])

    def test_private_exercises_and_goal_fields(self):
        from .models import Exercise, Workout
        from .serializers import FitnessGoalSerializer
        self.assertIn('progress', FitnessGoalSerializer().fields)
        own = Workout.objects.create(user=self.owner, name='Walk', duration_minutes=10)
        Exercise.objects.create(name='Attached', workout=own, sets=1, reps=5)
        Exercise.objects.create(name='Orphan', sets=1, reps=5)
        path = '/api/exercises/'
        self.assertEqual([r['name'] for r in self.client.get(path).data['results']], ['Attached'])
        self.assertEqual(self.client.post(path, {'name': 'Orphan'}, format='json').status_code, 400)
        self.client.force_authenticate(user=self.other)
        self.assertEqual(self.client.get(path).data['count'], 0)
        self.assertEqual(self.client.post('/api/workouts/', {'id': str(own.pk), 'name': 'Walk', 'duration_minutes': 10}, format='json').status_code, 400)

    def test_workout_sync_keeps_immutable_identity(self):
        from .models import Workout
        a = Workout.objects.create(user=self.owner, name='Walk', duration_minutes=15)
        b = Workout.objects.create(user=self.other, name='Run', duration_minutes=20)
        path = f'/api/workouts/{a.pk}/'
        self.assertEqual(self.client.patch(path, {'id': str(b.pk)}, format='json').status_code, 400)
        self.assertEqual(self.client.get(f'/api/workouts/{b.pk}/').status_code, 404)
        for _ in range(2):
            self.assertEqual(self.client.patch(path, {'id': str(a.pk), 'duration_minutes': 25}, format='json').status_code, 200)
        self.assertEqual(Workout.objects.count(), 2)

    def test_logout_revokes_token_for_sync_and_chat(self):
        self.assertEqual(self.client.get('/api/sync/status/').status_code, 200)
        self.assertEqual(self.client.post('/api/auth/logout/').status_code, 200)
        for path in [self.chat, '/api/sync/status/']:
            self.assertIn(self.client.get(path).status_code, [401, 403])
