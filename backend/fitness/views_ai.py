from django.shortcuts import get_object_or_404
from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated

from .models import (
    RecoveryStatus, RecoveryRecommendation, MealPlan, DailyLog, MacroBurn,
    Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation
)
from .serializers import (
    RecoveryStatusSerializer, RecoveryRecommendationSerializer, MealPlanSerializer,
    DailyLogSerializer, MacroBurnSerializer, InsightSerializer, GoalSerializer,
    WorkoutEffectivenessSerializer, RecoveryCorrelationSerializer
)
from .services.ollama import (
    call_ollama_recovery_analysis,
    call_ollama_nutrition_targets,
    call_ollama_recipe_recommendations,
    call_ollama_insights
)


class RecoveryStatusViewSet(viewsets.ModelViewSet):
    queryset = RecoveryStatus.objects.all()
    serializer_class = RecoveryStatusSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['is_processed']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        workout = serializer.validated_data.get('workout')
        if workout:
            analysis = call_ollama_recovery_analysis(
                workout_name=workout.name,
                duration_minutes=workout.duration_minutes,
                intensity=getattr(workout, 'intensity', 5.0) / 10.0,
                recent_workload=0,
                sleep_quality=8.0,
                hrv_trend_score=70.0
            )
            
            if not analysis:
                return
            RecoveryStatus.objects.create(
                user=workout.user,
                workout=workout,
                sleep_hours=serializer.validated_data.get('sleep_hours', 8.0),
                hrv_score=serializer.validated_data.get('hrv_score', 70.0),
                mood=serializer.validated_data.get('mood', 'neutral'),
                energy_level=serializer.validated_data.get('energy_level', 7.0),
                recovery_score=analysis.get('recovery_score', 75.0),
                recommendation=analysis.get('recommendation', 'normal_training'),
                reasoning=analysis.get('reasoning', ''),
                tips=analysis.get('tips', ['Stay hydrated']),
                is_processed=False
            )

    @action(detail=False, methods=['get'])
    def daily_status(self, request):
        user = request.user
        today = RecoveryStatus.objects.filter(
            user=user,
            workout_completed__date__day='today'
        ).latest('created_at')
        
        return Response({
            'status': 'ok' if today else 'no_recent_workouts',
            'recovery_score': float(today.recovery_score) if today else 75.0,
            'recommendation': today.recommendation if today else 'normal_training',
            'reasoning': today.reasoning if today else 'No recent workouts',
            'tips': today.tips if today else ['Stay hydrated'],
            'last_workout': today.workout_completed.name if today and today.workout_completed else None
        })

    @action(detail=True, methods=['post'])
    def log_metrics(self, request, pk=None):
        recovery = self.get_object()
        recovery.sleep_hours = request.data.get('sleep_hours', recovery.sleep_hours)
        recovery.hrv_score = request.data.get('hrv_score', recovery.hrv_score)
        recovery.mood = request.data.get('mood', recovery.mood)
        recovery.energy_level = request.data.get('energy_level', recovery.energy_level)
        recovery.save()
        
        return Response({
            'message': 'Metrics logged successfully',
            'recovery_score': float(recovery.recovery_score),
            'recommendation': recovery.recommendation
        })

    @action(detail=False, methods=['get'])
    def history(self, request):
        user = request.user
        limit = request.query_params.get('limit', 30)
        
        history = RecoveryStatus.objects.filter(
            user=user,
            workout_completed__isnull=False
        ).order_by('-created_at')[:limit]
        
        data = []
        for item in history:
            data.append({
                'date': item.created_at.strftime('%Y-%m-%d'),
                'recovery_score': float(item.recovery_score),
                'recommendation': item.recommendation,
                'sleep_hours': float(item.sleep_hours),
                'hrv_score': float(item.hrv_score)
            })
        
        return Response({'history': data})


class RecoveryRecommendationViewSet(viewsets.ModelViewSet):
    queryset = RecoveryRecommendation.objects.all()
    serializer_class = RecoveryRecommendationSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['recommended_action']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get'])
    def recent(self, request):
        user = request.user
        limit = request.query_params.get('limit', 10)
        
        recommendations = RecoveryRecommendation.objects.filter(
            user=user
        ).order_by('-created_at')[:limit]
        
        return Response({
            'count': recommendations.count(),
            'recommendations': [
                {
                    'id': str(r.id),
                    'recommended_action': r.recommended_action,
                    'reason': r.reason,
                    'confidence_score': float(r.confidence_score),
                    'tips': r.tips,
                    'created_at': r.created_at.strftime('%Y-%m-%d %H:%M')
                }
                for r in recommendations
            ]
        })


class MealPlanViewSet(viewsets.ModelViewSet):
    queryset = MealPlan.objects.all()
    serializer_class = MealPlanSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['day_of_week']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['post'])
    def generate(self, request):
        preferences = UserPreferences.objects.filter(user=request.user).first()
        
        if not preferences:
            return Response({
                'error': 'Please set up your preferences first'
            }, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            targets = call_ollama_nutrition_targets(
                username=request.user.username,
                goal=preferences.goal,
                height_inches=preferences.height_inches,
                weight_kg=preferences.weight_kg,
                age=preferences.age,
                gender=preferences.gender,
                workout_burn=0,
                last_week_weights=[],
                preferences=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                disliked_foods=str(preferences.disliked_foods) if preferences.disliked_foods else None
            )
            
            if not targets:
                return Response({'detail': 'Nutrition targets unavailable.'}, status=503)
            for day in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']:
                MealPlan.objects.get_or_create(
                    user=request.user,
                    day_of_week=day,
                    defaults={
                        'target_calories': targets.get('target_calories', 2000),
                        'protein_grams': targets.get('protein_grams', 150),
                        'carbs_grams': targets.get('carbs_grams', 200),
                        'fat_grams': targets.get('fat_grams', 65),
                        'meal_slots': targets.get('meal_slots', ['breakfast', 'lunch', 'dinner', 'snack']),
                        'is_processed': True
                    }
                )
            
            return Response({
                'message': 'Meal plan generated successfully',
                'plan': targets
            })
            
        except Exception as e:
            return Response({
                'error': str(e)
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


class DailyLogViewSet(viewsets.ModelViewSet):
    queryset = DailyLog.objects.all()
    serializer_class = DailyLogSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['date']
    ordering_fields = ['-date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        user = self.request.user
        today = self._get_today()
        
        DailyLog.objects.get_or_create(
            user=user,
            date=today,
            defaults=serializer.validated_data
        )

    @action(detail=True, methods=['post'])
    def add_meal(self, request, pk=None):
        log = self.get_object()
        
        meal_data = {
            'name': request.data.get('name', 'Added Meal'),
            'type': request.data.get('type', 'OTHER'),
            'calories': request.data.get('calories', 0),
            'protein': request.data.get('protein', 0),
            'carbs': request.data.get('carbs', 0),
            'fat': request.data.get('fat', 0)
        }
        
        log.meals.append(meal_data)
        log.total_calories += meal_data['calories']
        log.total_protein += meal_data['protein']
        log.total_carbs += meal_data['carbs']
        log.total_fat += meal_data['fat']
        log.save()
        
        return Response({
            'message': 'Meal added successfully',
            'log': log
        })


class MacroBurnViewSet(viewsets.ModelViewSet):
    queryset = MacroBurn.objects.all()
    serializer_class = MacroBurnSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['date']
    ordering_fields = ['-date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=True, methods=['get'])
    def daily_budget(self, request, pk=None):
        log = self.get_object()
        preferences = UserPreferences.objects.filter(user=request.user).first()
        
        if not preferences:
            return Response({
                'error': 'Please set up preferences first'
            }, status=status.HTTP_400_BAD_REQUEST)
        
        today = self._get_today()
        today_log = DailyLog.objects.filter(user=request.user, date=today).first()
        
        target_calories = preferences.target_calories if hasattr(preferences, 'target_calories') else 2000
        burned_calories = sum(mb.calories_burned for mb in MacroBurn.objects.filter(
            user=request.user,
            date__day=today.day
        ))
        
        remaining = target_calories - burned_calories
        
        return Response({
            'date': today.strftime('%Y-%m-%d'),
            'target_calories': target_calories,
            'burned_calories': burned_calories,
            'remaining_calories': remaining,
            'percentage_burned': float((burned_calories / target_calories) * 100) if target_calories else 0
        })


class InsightViewSet(viewsets.ModelViewSet):
    queryset = Insight.objects.all()
    serializer_class = InsightSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['metric', 'is_relevant']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        user = self.request.user
        
        workouts = Workout.objects.filter(
            user=user,
            date__gte=self._now() - self._timedelta(days=7)
        )
        
        workouts_by_day = {}
        exercise_totals = {}
        
        for w in workouts:
            day = w.date.strftime("%A")
            workouts_by_day[day] = workouts_by_day.get(day, 0) + w.duration_minutes / 60.0
            
            exercises = getattr(w, 'exercises', [])
            for exercise in exercises:
                key = f"{exercise.name}"
                exercise_totals[key] = exercise_totals.get(key, 0) + exercise.reps
        
        from .services.ollama import call_ollama_insights
        insights = call_ollama_insights(
            workouts_by_day=workouts_by_day,
            exercise_totals=exercise_totals,
            recent_workouts_count=0,
            period_days=7
        )
        
        for insight in insights:
            try:
                Insight.objects.get_or_create(
                    user=user,
                    defaults={
                        'metric': 'strength',
                        'title': insight.get('title', 'Insight'),
                        'message': insight.get('message', ''),
                        'value': 50.0,
                        'trend': 'improving',
                        'chart_data': insight.get('chart_data', []),
                        'actionable': insight.get('actionable', 'Keep training!'),
                        'confidence_score': 0.8,
                        'is_relevant': True,
                        'created_at': self._now()
                    }
                )
            except:
                pass

    @action(detail=False, methods=['get'])
    def weekly(self, request):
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


class GoalViewSet(viewsets.ModelViewSet):
    queryset = Goal.objects.all()
    serializer_class = GoalSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['status']
    ordering_fields = ['-streak_days']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, request):
        user = request.user
        goal_data = {
            'title': request.data.get('title', 'New Goal'),
            'metric': request.data.get('metric', 'strength'),
            'target_value': request.data.get('target_value', 100),
            'current_value': request.data.get('current_value', 0),
            'unit': request.data.get('unit', 'kg'),
            'status': request.data.get('status', 'in_progress'),
            'target_date': request.data.get('target_date'),
            'description': request.data.get('description', ''),
            'created_at': self._now()
        }
        
        Goal.objects.create(user=user, **goal_data)

    @action(detail=True, methods=['post'])
    def update_progress(self, request, pk=None):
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


class WorkoutEffectivenessViewSet(viewsets.ModelViewSet):
    queryset = WorkoutEffectiveness.objects.all()
    serializer_class = WorkoutEffectivenessSerializer
    permission_classes = [IsAuthenticated]
    filterset_fields = ['exercise_name']
    ordering_fields = ['-last_performed']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, request):
        user = self.request.user
        exercise_data = {
            'exercise_name': request.data.get('exercise_name', 'Exercise'),
            'total_sets': request.data.get('total_sets', 0),
            'total_reps': request.data.get('total_reps', 0),
            'average_intensity': request.data.get('average_intensity', 5),
            'peak_weight': request.data.get('peak_weight', 0),
            'improvement_rate': request.data.get('improvement_rate', 0),
            'created_at': self._now()
        }
        
        WorkoutEffectiveness.objects.get_or_create(
            user=user,
            exercise_name=exercise_data['exercise_name'],
            defaults=exercise_data
        )

    @action(detail=False, methods=['get'])
    def top_exercises(self, request):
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
