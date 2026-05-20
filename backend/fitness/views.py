from django.db.models import Q
from rest_framework import viewsets

from .models import (
    Workout, Exercise, Meal, FitnessGoal, DailyActivity,
    RecoveryStatus, RecoveryRecommendation,
    MealPlan, MealRecipe, DailyLog, MacroBurn, UserPreferences,
    Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation,
)
from .serializers import (
    WorkoutSerializer, ExerciseSerializer, MealSerializer, FitnessGoalSerializer,
    DailyActivitySerializer, RecoveryStatusSerializer, RecoveryRecommendationSerializer,
    MealPlanSerializer, MealRecipeSerializer, DailyLogSerializer, MacroBurnSerializer,
    UserPreferencesSerializer, InsightSerializer, GoalSerializer,
    WorkoutEffectivenessSerializer, RecoveryCorrelationSerializer,
)


class OwnedByRequestUserMixin:
    """Filter and write user-owned models by the token-authenticated user."""

    user_field = 'user'

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        if not getattr(user, 'is_authenticated', False):
            return queryset.none()
        return queryset.filter(**{self.user_field: user})

    def perform_create(self, serializer):
        serializer.save(**{self.user_field: self.request.user})

    def perform_update(self, serializer):
        serializer.save(**{self.user_field: self.request.user})


class WorkoutViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = Workout.objects.prefetch_related('exercises').all()
    serializer_class = WorkoutSerializer
    filterset_fields = ['type', 'is_favorite', 'date']
    search_fields = ['name']
    ordering_fields = ['date', 'duration_minutes', 'calories_burned', 'name']


class ExerciseViewSet(viewsets.ModelViewSet):
    serializer_class = ExerciseSerializer
    filterset_fields = ['workout']
    search_fields = ['name']
    ordering_fields = ['name', 'sets', 'reps']

    def get_queryset(self):
        user = self.request.user
        if not getattr(user, 'is_authenticated', False):
            return Exercise.objects.none()
        return Exercise.objects.select_related('workout').filter(Q(workout__user=user) | Q(workout__isnull=True))


class MealViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = Meal.objects.all()
    serializer_class = MealSerializer
    filterset_fields = ['type', 'date']
    search_fields = ['name']
    ordering_fields = ['date', 'calories', 'protein', 'carbs', 'fat', 'name']


class FitnessGoalViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = FitnessGoal.objects.all()
    serializer_class = FitnessGoalSerializer
    filterset_fields = ['type', 'is_completed']
    search_fields = ['title', 'goal_description']
    ordering_fields = ['end_date', 'current_value', 'target_value', 'title']


class DailyActivityViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = DailyActivity.objects.all()
    serializer_class = DailyActivitySerializer
    filterset_fields = ['date']
    ordering_fields = ['date', 'steps', 'active_minutes', 'calories_burned', 'distance_kilometers']


# The following viewsets are kept for compatibility with older imports/routes.
# Focused phase modules contain the active custom actions.
class RecoveryStatusViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = RecoveryStatus.objects.all()
    serializer_class = RecoveryStatusSerializer


class RecoveryRecommendationViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = RecoveryRecommendation.objects.all()
    serializer_class = RecoveryRecommendationSerializer


class MealPlanViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = MealPlan.objects.all()
    serializer_class = MealPlanSerializer


class MealRecipeViewSet(viewsets.ModelViewSet):
    queryset = MealRecipe.objects.all()
    serializer_class = MealRecipeSerializer


class DailyLogViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = DailyLog.objects.all()
    serializer_class = DailyLogSerializer


class MacroBurnViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = MacroBurn.objects.all()
    serializer_class = MacroBurnSerializer


class UserPreferencesViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = UserPreferences.objects.all()
    serializer_class = UserPreferencesSerializer


class InsightViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = Insight.objects.all()
    serializer_class = InsightSerializer


class GoalViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = Goal.objects.all()
    serializer_class = GoalSerializer


class WorkoutEffectivenessViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = WorkoutEffectiveness.objects.all()
    serializer_class = WorkoutEffectivenessSerializer


class RecoveryCorrelationViewSet(OwnedByRequestUserMixin, viewsets.ModelViewSet):
    queryset = RecoveryCorrelation.objects.all()
    serializer_class = RecoveryCorrelationSerializer
