from .services.coach_policy import POLICY, SAFETY, conversation_prompt, permitted_reply, request_boundary, safe_redirect

from django.db.models import Max
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import (
    AIChatMessage,
    BadgeUser,
    DailyActivity,
    FitnessGoal,
    Meal,
    Workout,
    WorkoutPlan,
    WorkoutSession,
)
from .services.ollama import OLLAMA_MODEL, call_ollama_text
from .services.coach_rules import ENGINE, rule_reply


class CoachChatRequestSerializer(serializers.Serializer):
    message = serializers.CharField(max_length=4000)


class AIChatMessageSerializer(serializers.ModelSerializer):
    class Meta:
        model = AIChatMessage
        fields = ['id', 'role', 'content', 'model', 'data_snapshot', 'created_at']
        read_only_fields = fields


def build_user_fitness_context(user):
    workouts = Workout.objects.filter(user=user).order_by('-date')[:8]
    meals = Meal.objects.filter(user=user).order_by('-date')[:8]
    goals = FitnessGoal.objects.filter(user=user).order_by('is_completed', 'end_date')[:8]
    activities = DailyActivity.objects.filter(user=user).order_by('-date')[:7]
    plans = WorkoutPlan.objects.filter(user=user).order_by('-created_at')[:5]
    sessions = WorkoutSession.objects.filter(user=user).order_by('-date_completed')[:5]
    badges = BadgeUser.objects.filter(user=user).select_related('badge').order_by('-earned_at')[:8]

    return {
        'counts': {
            'workouts': Workout.objects.filter(user=user).count(),
            'meals': Meal.objects.filter(user=user).count(),
            'goals': FitnessGoal.objects.filter(user=user).count(),
            'daily_activities': DailyActivity.objects.filter(user=user).count(),
            'workout_plans': WorkoutPlan.objects.filter(user=user).count(),
            'workout_sessions': WorkoutSession.objects.filter(user=user).count(),
            'badges_earned': BadgeUser.objects.filter(user=user).count(),
            'chat_messages': AIChatMessage.objects.filter(user=user).count(),
        },
        'latest': {
            'workouts': [
                {
                    'name': w.name,
                    'type': w.type,
                    'duration_minutes': w.duration_minutes,
                    'calories_burned': w.calories_burned,
                    'date': w.date.isoformat(),
                }
                for w in workouts
            ],
            'meals': [
                {
                    'name': m.name,
                    'type': m.type,
                    'calories': m.calories,
                    'protein': float(m.protein),
                    'carbs': float(m.carbs),
                    'fat': float(m.fat),
                    'date': m.date.isoformat(),
                }
                for m in meals
            ],
            'goals': [
                {
                    'title': g.title,
                    'type': g.type,
                    'current_value': float(g.current_value),
                    'target_value': float(g.target_value),
                    'unit': g.unit,
                    'is_completed': g.is_completed,
                    'end_date': g.end_date.isoformat(),
                }
                for g in goals
            ],
            'daily_activities': [
                {
                    'date': a.date.isoformat(),
                    'steps': a.steps,
                    'active_minutes': a.active_minutes,
                    'calories_burned': a.calories_burned,
                    'distance_kilometers': float(a.distance_kilometers),
                }
                for a in activities
            ],
            'workout_plans': [
                {
                    'name': p.name,
                    'difficulty': p.difficulty,
                    'duration_minutes': p.duration_minutes,
                    'equipment_required': p.equipment_required,
                    'tags': p.tags,
                    'created_at': p.created_at.isoformat(),
                }
                for p in plans
            ],
            'workout_sessions': [
                {
                    'name': s.workout_plan.name if s.workout_plan else 'Custom Workout',
                    'duration_minutes': s.duration_minutes,
                    'rating': s.rating,
                    'completion_rate': float(s.completion_rate),
                    'date_completed': s.date_completed.isoformat(),
                }
                for s in sessions
            ],
            'badges': [
                {
                    'name': b.badge.name if b.badge else 'Unknown badge',
                    'notes': b.notes,
                    'earned_at': b.earned_at.isoformat(),
                }
                for b in badges
            ],
        },
    }


def latest_server_update(user):
    candidates = [
        Workout.objects.filter(user=user).aggregate(v=Max('updated_at'))['v'],
        Meal.objects.filter(user=user).aggregate(v=Max('updated_at'))['v'],
        FitnessGoal.objects.filter(user=user).aggregate(v=Max('updated_at'))['v'],
        DailyActivity.objects.filter(user=user).aggregate(v=Max('updated_at'))['v'],
        WorkoutPlan.objects.filter(user=user).aggregate(v=Max('updated_at'))['v'],
        AIChatMessage.objects.filter(user=user).aggregate(v=Max('created_at'))['v'],
    ]
    latest = max([value for value in candidates if value is not None], default=None)
    return latest.isoformat() if latest else None


class SyncStatusView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        context = build_user_fitness_context(request.user)
        return Response({
            'server_time': timezone.now().isoformat(),
            'latest_server_update': latest_server_update(request.user),
            'user': {
                'id': request.user.id,
                'username': request.user.username,
                'email': request.user.email,
                'first_name': request.user.first_name,
                'last_name': request.user.last_name,
            },
            **context,
        })


class CoachChatView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        limit = serializers.IntegerField(min_value=1, max_value=100).run_validation(
            request.query_params.get('limit', 30)
        )
        messages = AIChatMessage.objects.filter(user=request.user).order_by('-created_at')[:limit]
        messages = list(reversed(messages))
        return Response({
            'model': OLLAMA_MODEL,
            'messages': AIChatMessageSerializer(messages, many=True).data,
        })

    def post(self, request):
        serializer = CoachChatRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user_message = serializer.validated_data['message'].strip()

        boundary = request_boundary(user_message)
        if boundary == SAFETY:
            return Response({'detail': SAFETY}, status=400)

        context = build_user_fitness_context(request.user)
        recent_history = list(AIChatMessage.objects.filter(user=request.user).order_by('-created_at')[:6])
        # A saved outage question is not context for an unrelated later request.
        pairs = [(older, newer) for newer, older in zip(recent_history, recent_history[1:])
                 if older.role == 'user' and newer.role == 'assistant']
        previous = recent_history[0].data_snapshot.get('plan', {}) if recent_history and recent_history[0].role == 'assistant' else {}
        if boundary:
            reply, plan, source = boundary, {}, 'RepSprout policy'
            user_message = 'Outside Coach scope (message omitted)'
        else:
            reply, plan = rule_reply(request.user, user_message, previous)
            source = ENGINE if reply else OLLAMA_MODEL
        user_record = AIChatMessage.objects.create(
            user=request.user,
            role='user',
            content=user_message,
            data_snapshot={'counts': context['counts']},
            model=source,
        )

        if not reply:
            prompt = conversation_prompt(user_message, pairs, context)
            result = call_ollama_text(prompt, system=POLICY)
            reply = None if result.get('error') else result.get('response')
            if isinstance(reply, str) and not permitted_reply(reply):
                reply, source = safe_redirect(user_message), 'RepSprout policy'
        if not isinstance(reply, str) or not reply.strip():
            return Response(
                {
                    'detail': 'Coach is temporarily unavailable. Your question was saved.',
                    'model': OLLAMA_MODEL,
                    'user_message': AIChatMessageSerializer(user_record).data,
                },
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        reply = reply.strip()
        assistant_record = AIChatMessage.objects.create(
            user=request.user,
            role='assistant',
            content=reply,
            data_snapshot={'counts': context['counts'], 'plan': plan},
            model=source,
        )

        messages = AIChatMessage.objects.filter(user=request.user).order_by('-created_at')[:30]
        messages = list(reversed(messages))
        return Response({
            'reply': reply,
            'model': source,
            'context_counts': context['counts'],
            'user_message': AIChatMessageSerializer(user_record).data,
            'assistant_message': AIChatMessageSerializer(assistant_record).data,
            'messages': AIChatMessageSerializer(messages, many=True).data,
        })
