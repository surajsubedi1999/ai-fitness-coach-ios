from rest_framework import viewsets
from django.contrib.auth.models import User
from .models import (
    Workout, Exercise, Meal, FitnessGoal, DailyActivity, 
    RecoveryStatus, RecoveryRecommendation,
    MealPlan, MealRecipe, DailyLog, MacroBurn, UserPreferences,
    Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation
)
from .serializers import (
    WorkoutSerializer, ExerciseSerializer, MealSerializer, FitnessGoalSerializer,
    DailyActivitySerializer, RecoveryStatusSerializer, RecoveryRecommendationSerializer,
    MealPlanSerializer, MealRecipeSerializer, DailyLogSerializer, MacroBurnSerializer,
    UserPreferencesSerializer, InsightSerializer, GoalSerializer,
    WorkoutEffectivenessSerializer, RecoveryCorrelationSerializer
)


class WorkoutViewSet(viewsets.ModelViewSet):
    queryset = Workout.objects.prefetch_related("exercises").all()
    serializer_class = WorkoutSerializer
    filterset_fields = ["type", "is_favorite", "date"]
    search_fields = ["name"]
    ordering_fields = ["date", "duration_minutes", "calories_burned", "name"]


class ExerciseViewSet(viewsets.ModelViewSet):
    queryset = Exercise.objects.select_related("workout").all()
    serializer_class = ExerciseSerializer
    filterset_fields = ["workout"]
    search_fields = ["name"]
    ordering_fields = ["name", "sets", "reps"]


class MealViewSet(viewsets.ModelViewSet):
    queryset = Meal.objects.all()
    serializer_class = MealSerializer
    filterset_fields = ["type", "date"]
    search_fields = ["name"]
    ordering_fields = ["date", "calories", "protein", "carbs", "fat", "name"]


class FitnessGoalViewSet(viewsets.ModelViewSet):
    queryset = FitnessGoal.objects.all()
    serializer_class = FitnessGoalSerializer
    filterset_fields = ["type", "is_completed"]
    search_fields = ["title", "goal_description"]
    ordering_fields = ["end_date", "current_value", "target_value", "title"]


class DailyActivityViewSet(viewsets.ModelViewSet):
    queryset = DailyActivity.objects.all()
    serializer_class = DailyActivitySerializer
    filterset_fields = ["date"]
    ordering_fields = ["date", "steps", "active_minutes", "calories_burned", "distance_kilometers"]
