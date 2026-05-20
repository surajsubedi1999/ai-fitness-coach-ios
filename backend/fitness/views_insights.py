from datetime import timedelta

from django.db.models import Avg, Sum
from django.utils import timezone
from rest_framework import viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation, Workout
from .serializers import (
    InsightSerializer,
    GoalSerializer,
    WorkoutEffectivenessSerializer,
    RecoveryCorrelationSerializer,
)


def request_user_or_none(request):
    user = getattr(request, 'user', None)
    return user if getattr(user, 'is_authenticated', False) else None


class InsightViewSet(viewsets.ModelViewSet):
    """Generate and retrieve actionable fitness insights."""
    queryset = Insight.objects.all()
    serializer_class = InsightSerializer
    permission_classes = []
    filterset_fields = ['metric', 'is_relevant']
    ordering_fields = ['created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=False, methods=['get'])
    def weekly(self, request):
        insights = self.get_queryset().filter(metric='strength').order_by('-created_at')[:10]
        return Response({'insights': InsightSerializer(insights, many=True).data})

    @action(detail=False, methods=['get'])
    def trends(self, request):
        user = request_user_or_none(request)
        periods = request.query_params.get('periods', '7,30,90').split(',')
        trends = []
        for period in periods:
            try:
                days = int(period)
            except ValueError:
                continue
            workouts = Workout.objects.filter(date__gte=timezone.now() - timedelta(days=days))
            if user:
                workouts = workouts.filter(user=user)
            avg_duration = workouts.aggregate(avg=Avg('duration_minutes'))['avg'] or 0
            total_calories = workouts.aggregate(total=Sum('calories_burned'))['total'] or 0
            trends.append({
                'period_days': days,
                'average_duration_minutes': float(avg_duration),
                'total_calories_burned': total_calories,
                'workout_count': workouts.count(),
            })
        return Response({'trends': trends})

    @action(detail=False, methods=['get'])
    def recovery_correlation(self, request):
        correlations = RecoveryCorrelation.objects.all().order_by('-created_at')[:10]
        user = request_user_or_none(request)
        if user:
            correlations = correlations.filter(user=user)
        return Response({'correlations': RecoveryCorrelationSerializer(correlations, many=True).data})


class GoalViewSet(viewsets.ModelViewSet):
    """Create, track, and manage AI/insight goals."""
    queryset = Goal.objects.all()
    serializer_class = GoalSerializer
    permission_classes = []
    filterset_fields = ['status']
    ordering_fields = ['streak_days']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=True, methods=['post'])
    def update_progress(self, request, pk=None):
        goal = self.get_object()
        goal.current_value = request.data.get('current_value', goal.current_value)
        goal.status = request.data.get('status', goal.status)
        goal.streak_days = request.data.get('streak_days', goal.streak_days)
        goal.save()
        return Response({'goal': GoalSerializer(goal).data, 'percentage_complete': float(goal.percentage_complete)})

    @action(detail=False, methods=['get'])
    def active(self, request):
        goals = self.get_queryset().filter(status='in_progress').order_by('-streak_days')
        return Response({'goals': GoalSerializer(goals, many=True).data})

    @action(detail=True, methods=['post'])
    def complete(self, request, pk=None):
        goal = self.get_object()
        goal.status = 'completed'
        goal.target_date = timezone.now()
        goal.save()
        return Response({'message': 'Goal completed!', 'goal': GoalSerializer(goal).data})


class WorkoutEffectivenessViewSet(viewsets.ModelViewSet):
    """Track which exercises work best."""
    queryset = WorkoutEffectiveness.objects.all()
    serializer_class = WorkoutEffectivenessSerializer
    permission_classes = []
    filterset_fields = ['exercise_name']
    ordering_fields = ['last_performed']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=False, methods=['get'])
    def top_exercises(self, request):
        exercises = self.get_queryset().order_by('-last_performed')[:5]
        return Response({'top_exercises': WorkoutEffectivenessSerializer(exercises, many=True).data})
