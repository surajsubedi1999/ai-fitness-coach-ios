import json
from json import JSONDecodeError

from django.db.models import Avg
from rest_framework import viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import WorkoutPlan, ExerciseLibrary, WorkoutSession
from .serializers import WorkoutPlanSerializer, ExerciseLibrarySerializer, WorkoutSessionSerializer
from .services.ollama import call_ollama


def request_user_or_none(request):
    user = getattr(request, 'user', None)
    return user if getattr(user, 'is_authenticated', False) else None


class WorkoutPlanViewSet(viewsets.ModelViewSet):
    """
    Workout Plans API

    Generate and manage personalized workout plans.
    """
    queryset = WorkoutPlan.objects.all()
    serializer_class = WorkoutPlanSerializer
    permission_classes = []
    filterset_fields = ['difficulty', 'equipment_required']
    ordering_fields = ['created_at', 'duration_minutes']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    @action(detail=False, methods=['get', 'post'])
    def generate(self, request):
        """Generate a personalized workout using Ollama, with deterministic fallback."""
        params = request.data if request.method == 'POST' else request.query_params
        user = request_user_or_none(request)

        goal = params.get('goal') or getattr(user, 'goal', 'strength')
        fitness_level = params.get('fitness_level') or getattr(user, 'fitness_level', 'intermediate')
        equipment = params.get('equipment') or 'bodyweight'
        duration = int(params.get('duration') or 45)
        energy = params.get('energy') or 'medium'
        focus = params.get('focus') or ['strength']
        avoid = params.get('avoid') or []

        prompt = f"""Generate a workout for:
- User goal: {goal}
- Fitness level: {fitness_level}
- Available equipment: {equipment}
- Location: {params.get('location', 'home') or 'home'}
- Time available: {duration} minutes
- Energy level: {energy}
- Focus areas: {focus}
- Avoid: {avoid}

Return JSON only:
{{
  "name": "<workout name>",
  "difficulty": "<beginner/intermediate/advanced>",
  "duration": <minutes>,
  "exercises": [
    {{
      "exercise": "<exercise name>",
      "sets": <number>,
      "reps_range": "<range or AMRAP>",
      "rest_seconds": <number>,
      "instructions": "<brief>",
      "video_url": null
    }}
  ],
  "warmup": [],
  "cooldown": []
}}
"""

        workout = None
        result = call_ollama(prompt)
        if result.get('error') is None and result.get('response'):
            try:
                workout = json.loads(result['response'])
            except (JSONDecodeError, TypeError):
                workout = None

        if workout is None:
            workout = self._fallback_workout(goal, fitness_level, equipment, duration, energy)
            fallback = True
        else:
            fallback = False

        plan = WorkoutPlan.objects.create(
            user=user,
            name=workout.get('name', 'Generated Workout'),
            description=workout.get('description', f'{duration}-minute {goal} workout'),
            exercises_json=workout.get('exercises', []),
            difficulty=workout.get('difficulty', fitness_level),
            duration_minutes=workout.get('duration', duration),
            equipment_required=equipment,
            warmup_exercises=workout.get('warmup', []),
            cooldown_exercises=workout.get('cooldown', []),
            tags=['generated', str(goal), str(energy)],
        )

        return Response({
            'message': 'Workout generated successfully' if not fallback else 'Template workout generated successfully',
            'fallback': fallback,
            'plan': WorkoutPlanSerializer(plan).data,
        })

    @action(detail=True, methods=['post'])
    def complete(self, request, pk=None):
        """Mark a workout plan as completed."""
        plan = self.get_object()
        session = WorkoutSession.objects.create(
            user=request_user_or_none(request) or plan.user,
            workout_plan=plan,
            exercises_completed=request.data.get('exercises', []),
            actual_sets=request.data.get('sets', []),
            actual_reps=request.data.get('reps', []),
            notes=request.data.get('notes', ''),
            duration_minutes=request.data.get('duration', plan.duration_minutes),
            rating=request.data.get('rating', 5),
            perceived_exhaustion=request.data.get('exhaustion', 5),
        )

        return Response({
            'message': 'Workout completed!',
            'session': WorkoutSessionSerializer(session).data,
        })

    @staticmethod
    def _fallback_workout(goal, fitness_level, equipment, duration, energy):
        return {
            'name': f'{str(goal).title()} Builder',
            'difficulty': fitness_level or 'intermediate',
            'duration': duration,
            'exercises': [
                {'exercise': 'Bodyweight Squat', 'sets': 3, 'reps_range': '10-15', 'rest_seconds': 60, 'instructions': 'Keep chest tall and knees tracking over toes.', 'video_url': None},
                {'exercise': 'Push-up', 'sets': 3, 'reps_range': '8-12', 'rest_seconds': 60, 'instructions': 'Keep a straight line from shoulders to heels.', 'video_url': None},
                {'exercise': 'Reverse Lunge', 'sets': 3, 'reps_range': '8 each side', 'rest_seconds': 60, 'instructions': 'Step back softly and drive through the front foot.', 'video_url': None},
                {'exercise': 'Plank', 'sets': 3, 'reps_range': '30-45 sec', 'rest_seconds': 45, 'instructions': 'Brace your core and breathe steadily.', 'video_url': None},
            ],
            'warmup': ['March in place', 'Arm circles', 'Hip hinges'],
            'cooldown': ['Child pose', 'Hamstring stretch', 'Box breathing'],
        }


class ExerciseLibraryViewSet(viewsets.ModelViewSet):
    """Browse and search the exercise library."""
    queryset = ExerciseLibrary.objects.all()
    serializer_class = ExerciseLibrarySerializer
    permission_classes = []
    filterset_fields = ['category', 'difficulty']
    search_fields = ['name', 'muscles_targeted']

    @action(detail=True, methods=['get'])
    def progressions(self, request, pk=None):
        exercise = self.get_object()
        return Response({'progressions': exercise.progressions})

    @action(detail=True, methods=['get'])
    def regressions(self, request, pk=None):
        exercise = self.get_object()
        return Response({'regressions': exercise.regressions})


class WorkoutSessionViewSet(viewsets.ModelViewSet):
    """Track completed workout sessions."""
    queryset = WorkoutSession.objects.all()
    serializer_class = WorkoutSessionSerializer
    permission_classes = []
    filterset_fields = ['date_completed', 'workout_plan']
    ordering_fields = ['date_completed']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    @action(detail=False, methods=['get'])
    def history(self, request):
        limit = int(request.query_params.get('limit', 20))
        history = self.get_queryset().order_by('-date_completed')[:limit]

        return Response({
            'sessions': [
                {
                    'id': str(s.id),
                    'name': s.workout_plan.name if s.workout_plan else 'Custom Workout',
                    'date_completed': s.date_completed.strftime('%Y-%m-%d'),
                    'duration_minutes': s.duration_minutes,
                    'rating': s.rating,
                    'completion_rate': float(s.completion_rate),
                }
                for s in history
            ]
        })

    @action(detail=False, methods=['get'])
    def stats(self, request):
        workouts = self.get_queryset()
        total_workouts = workouts.count()
        total_duration = sum(s.duration_minutes for s in workouts)
        avg_rating = workouts.aggregate(avg=Avg('rating'))['avg'] or 0
        avg_completion = 0
        if total_workouts:
            avg_completion = sum(float(s.completion_rate) for s in workouts) / total_workouts

        return Response({
            'total_workouts': total_workouts,
            'total_duration_minutes': total_duration,
            'average_rating': round(float(avg_rating), 2),
            'average_completion_rate': round(avg_completion, 2),
        })
