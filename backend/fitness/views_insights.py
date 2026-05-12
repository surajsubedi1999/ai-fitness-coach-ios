from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated
from django.db.models import Q, Sum, Avg
from django.utils import timezone
from datetime import timedelta

from .models import Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation, Workout


class InsightViewSet(viewsets.ModelViewSet):
    """
    Fitness Insights API
    
    Generate actionable insights from workout data using AI.
    """
    queryset = Insight.objects.all()
    serializer_class = 'fitness.serializers.InsightSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['metric', 'is_relevant']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        """Generate insights for user."""
        user = self.request.user
        
        # Aggregate workout data
        workouts = Workout.objects.filter(
            user=user,
            date__gte=timezone.now() - timedelta(days=7)
        )
        
        workouts_by_day = {}
        exercise_totals = {}
        recent_workouts_list = []
        
        for w in workouts:
            day = w.date.strftime("%A")
            workouts_by_day[day] = workouts_by_day.get(day, 0) + w.duration_minutes / 60.0
            
            # Exercise effectiveness
            exercises = getattr(w, 'exercises', [])
            for exercise in exercises:
                key = f"{exercise.name}"
                exercise_totals[key] = exercise_totals.get(key, 0) + exercise.reps
        
        # Call Ollama for insights
        from .services.ollama import call_ollama_insights
        insights = call_ollama_insights(
            workouts_by_day=workouts_by_day,
            exercise_totals=exercise_totals,
            recent_workouts_count=len(recent_workouts_list),
            period_days=7
        )
        
        # Create or update insights
        for insight in insights:
            try:
                Insight.objects.get_or_create(
                    user=user,
                    defaults={
                        'metric': 'strength',
                        'title': insight.get('title', 'Insight'),
                        'message': insight.get('message', ''),
                        'value': float(inset.get('chart_data', [{}])[0].get('intensity', 0) * 100 if isinstance(inset.get('chart_data'), list) else 50),
                        'trend': 'improving',
                        'chart_data': insight.get('chart_data', []),
                        'actionable': insight.get('actionable', 'Keep training!'),
                        'confidence_score': 0.8,
                        'is_relevant': True,
                        'created_at': timezone.now()
                    }
                )
            except:
                pass
    
    @action(detail=False, methods=['get'])
    def weekly(self, request):
        """Get week-over-week performance insights."""
        user = request.user
        limit = request.query_params.get('limit', 10)
        
        insights = Insight.objects.filter(
            user=user,
            metric='strength'
        ).order_by('-created_at')[:limit]
        
        return Response({
            'insights': [
                {
                    'id': str(insight.id),
                    'title': insight.title,
                    'message': insight.message,
                    'chart_data': insight.chart_data,
                    'actionable': insight.actionable
                }
                for insight in insights
            ]
        })

    @action(detail=False, methods=['get'])
    def trends(self, request):
        """Get long-term trends (30/60/90 days)."""
        user = request.user
        
        periods = request.query_params.get('periods', '7,30,90').split(',')
        trends = []
        
        for period in periods:
            try:
                days = int(period)
                workouts = Workout.objects.filter(
                    user=user,
                    date__gte=timezone.now() - timedelta(days=days)
                )
                
                avg_intensity = workouts.aggregate(Avg('duration_minutes'))['duration_minutes__avg'] or 0
                total_calories = workouts.aggregate(Sum('calories_burned'))['calories_burned__sum'] or 0
                
                trends.append({
                    'period_days': days,
                    'avg_intensity': float(avg_intensity),
                    'total_calories_burned': total_calories,
                    'workout_count': workouts.count()
                })
            except:
                continue
        
        return Response({'trends': trends})

    @action(detail=False, methods=['get'])
    def recovery_correlation(self, request):
        """Get recovery vs performance analysis."""
        user = request.user
        
        correlations = RecoveryCorrelation.objects.filter(
            user=user
        ).order_by('-created_at')[:10]
        
        return Response({
            'correlations': [
                {
                    'sleep_hours': float(c.sleep_hours),
                    'hrv_score': float(c.hrv_score),
                    'performance_score': float(c.performance_score),
                    'recovery_impact': c.recovery_impact
                }
                for c in correlations
            ]
        })


class GoalViewSet(viewsets.ModelViewSet):
    """
    Fitness Goals API
    
    Create, track, and manage fitness goals.
    """
    queryset = Goal.objects.all()
    serializer_class = 'fitness.serializers.GoalSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['status']
    ordering_fields = ['-streak_days']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, request):
        """Create goal for authenticated user."""
        user = request.user
        request = self.request
        
        goal_data = {
            'title': request.data.get('title', 'New Goal'),
            'metric': request.data.get('metric', 'strength'),
            'target_value': request.data.get('target_value', 100),
            'current_value': request.data.get('current_value', 0),
            'unit': request.data.get('unit', 'kg'),
            'status': request.data.get('status', 'in_progress'),
            'target_date': request.data.get('target_date'),
            'description': request.data.get('description', ''),
            'created_at': timezone.now()
        }
        
        Goal.objects.create(user=user, **goal_data)

    @action(detail=True, methods=['post'])
    def update_progress(self, request, pk=None):
        """Update goal progress."""
        goal = self.get_object()
        
        goal.current_value = request.data.get('current_value', goal.current_value)
        goal.status = request.data.get('status', goal.status)
        goal.streak_days = request.data.get('streak_days', goal.streak_days)
        goal.save()
        
        return Response({
            'goal': goal,
            'percentage_complete': float(goal.percentage_complete)
        })

    @action(detail=False, methods=['get'])
    def active(self, request):
        """Get active (non-completed) goals."""
        user = request.user
        goals = Goal.objects.filter(
            user=user,
            status='in_progress'
        ).order_by('-streak_days')
        
        return Response({
            'goals': [
                {
                    'id': str(g.id),
                    'title': g.title,
                    'target_value': float(g.target_value),
                    'current_value': float(g.current_value),
                    'percentage_complete': float(g.percentage_complete),
                    'streak_days': g.streak_days
                }
                for g in goals
            ]
        })

    @action(detail=True, methods=['post'])
    def complete(self, request, pk=None):
        """Mark goal as completed."""
        goal = self.get_object()
        
        goal.status = 'completed'
        goal.is_completed = True
        goal.target_date = timezone.now()
        goal.save()
        
        return Response({
            'message': 'Goal completed!',
            'goal': goal
        })


class WorkoutEffectivenessViewSet(viewsets.ModelViewSet):
    """
    Workout Effectiveness API
    
    Track which exercises work best.
    """
    queryset = WorkoutEffectiveness.objects.all()
    serializer_class = 'fitness.serializers.WorkoutEffectivenessSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['exercise_name']
    ordering_fields = ['-last_performed']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, request):
        """Record exercise effectiveness."""
        user = self.request.user
        exercise_data = {
            'exercise_name': request.data.get('exercise_name', 'Exercise'),
            'total_sets': request.data.get('total_sets', 0),
            'total_reps': request.data.get('total_reps', 0),
            'average_intensity': request.data.get('average_intensity', 5),
            'peak_weight': request.data.get('peak_weight', 0),
            'improvement_rate': request.data.get('improvement_rate', 0),
            'created_at': timezone.now()
        }
        
        WorkoutEffectiveness.objects.get_or_create(
            user=user,
            exercise_name=exercise_data['exercise_name'],
            defaults=exercise_data
        )

    @action(detail=False, methods=['get'])
    def top_exercises(self, request):
        """Get top exercises by effectiveness."""
        user = request.user
        
        exercises = WorkoutEffectiveness.objects.filter(
            user=user
        ).order_by('-last_performed')[:5]
        
        return Response({
            'top_exercises': [
                {
                    'name': e.exercise_name,
                    'total_sets': e.total_sets,
                    'average_intensity': float(e.average_intensity),
                    'peak_weight': float(e.peak_weight)
                }
                for e in exercises
            ]
        })
