from django.urls import path, include
from rest_framework.routers import DefaultRouter
from rest_framework.viewsets import ViewSet
from django.contrib.auth.models import User

from .views import (
    WorkoutViewSet, ExerciseViewSet, MealViewSet, FitnessGoalViewSet,
    DailyActivityViewSet
)
from .views_recovery import RecoveryStatusViewSet, RecoveryRecommendationViewSet
from .views_nutrition import MealPlanViewSet, DailyLogViewSet, MacroBurnViewSet
from .views_insights import InsightViewSet, GoalViewSet, WorkoutEffectivenessViewSet

app_name = 'fitness'

router = DefaultRouter()
router.register(r'workouts', WorkoutViewSet, basename='workout')
router.register(r'exercises', ExerciseViewSet, basename='exercise')
router.register(r'meals', MealViewSet, basename='meal')
router.register(r'goals', FitnessGoalViewSet, basename='fitnessgoal')
router.register(r'daily-activity', DailyActivityViewSet, basename='dailyactivity')

# Recovery API endpoints
router.register(r'recovery', RecoveryStatusViewSet, basename='recovery')
router.register(r'recommendations', RecoveryRecommendationViewSet, basename='recoveryrecommendation')

# Nutrition API endpoints
router.register(r'meal-plans', MealPlanViewSet, basename='mealplan')
router.register(r'daily-log', DailyLogViewSet, basename='dailylog')
router.register(r'macros/burned', MacroBurnViewSet, basename='macroburn')

# Insights API endpoints
router.register(r'insights', InsightViewSet, basename='insight')
router.register(r'goals', GoalViewSet, basename='goal')
router.register(r'workout-effectiveness', WorkoutEffectivenessViewSet, basename='workouteffectiveness')

urlpatterns = [
    path('', include(router.urls)),
    path('api/', include(router.urls)),
]

# Additional views for non-router endpoints
from django.views.decorators.csrf import csrf_exempt
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework.permissions import IsAuthenticated

class RecoveryAnalysisView(APIView):
    """
    POST /api/recovery/analyze/
    Submit workout data and get recovery recommendations
    """
    permission_classes = [IsAuthenticated]
    
    def post(self, request):
        from .services.ollama import call_ollama_recovery_analysis
        
        workout_data = request.data
        
        # Simulate workout completion
        workout = Workout.objects.create(
            user=request.user,
            name=workout_data.get('name', 'Workout'),
            duration_minutes=workout_data.get('duration_minutes', 60),
            calories_burned=workout_data.get('calories_burned', 300)
        )
        
        # Analyze recovery
        analysis = call_ollama_recovery_analysis(
            workout_name=workout.name,
            duration_minutes=workout.duration_minutes,
            intensity=workout.calories_burned / 50.0,
            recent_workload=0,
            sleep_quality=8.0,
            hrv_trend_score=70.0
        )
        
        return Response({
            'workout_id': str(workout.id),
            'recovery_score': analysis.get('recovery_score'),
            'recommendation': analysis.get('recommendation'),
            'reasoning': analysis.get('reasoning'),
            'tips': analysis.get('tips')
        })

class NutritionAnalysisView(APIView):
    """
    POST /api/nutrition/analyze/
    Calculate personalized nutrition targets
    """
    permission_classes = [IsAuthenticated]
    
    def post(self, request):
        from .services.ollama import call_ollama_nutrition_targets
        
        preferences = UserPreferences.objects.filter(
            user=request.user
        ).first()
        
        if not preferences:
            return Response({
                'error': 'Please set up your preferences first'
            }, status=400)
        
        targets = call_ollama_nutrition_targets(
            username=request.user.username,
            goal=preferences.goal,
            height_inches=preferences.height_inches,
            weight_kg=preferences.weight_kg,
            age=preferences.age,
            gender=preferences.gender,
            workout_burn=request.data.get('workout_burn', 0),
            last_week_weights=[],
            preferences=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
            disliked_foods=str(preferences.disliked_foods) if preferences.disliked_foods else None
        )
        
        return Response({
            'target_calories': targets.get('target_calories'),
            'protein_grams': targets.get('protein_grams'),
            'carbs_grams': targets.get('carbs_grams'),
            'fat_grams': targets.get('fat_grams'),
            'meal_slots': targets.get('meal_slots'),
            'reasoning': targets.get('reasoning')
        })

class InsightsView(APIView):
    """
    GET /api/insights/
    Get generated fitness insights
    """
    permission_classes = [IsAuthenticated]
    
    def get(self, request):
        from .models import Insight
        
        insights = Insight.objects.filter(
            user=request.user
        ).order_by('-created_at')[:10]
        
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

urlpatterns += [
    path('recovery/analyze/', RecoveryAnalysisView.as_view(), name='recovery-analyze'),
    path('nutrition/analyze/', NutritionAnalysisView.as_view(), name='nutrition-analyze'),
    path('insights/', InsightsView.as_view(), name='insights'),
]
