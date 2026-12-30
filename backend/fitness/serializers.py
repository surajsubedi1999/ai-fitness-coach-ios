from rest_framework import serializers
from django.contrib.auth.models import User
from .models import (
    Workout, Exercise, Meal, FitnessGoal, DailyActivity,
    RecoveryStatus, RecoveryRecommendation,
    MealPlan, MealRecipe, DailyLog, MacroBurn, UserPreferences,
    Insight, Goal, WorkoutEffectiveness, RecoveryCorrelation
)

class ClientOwnedUUIDModelSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)

    def validate_id(self, value):
        if self.instance is None and self.Meta.model.objects.filter(pk=value).exists():
            raise serializers.ValidationError('Record identifier unavailable.')
        if self.instance is not None and self.instance.pk != value:
            raise serializers.ValidationError('The record identifier cannot change.')
        return value

    def create(self, validated_data):
        return self.Meta.model.objects.create(**validated_data)


class WorkoutSerializer(ClientOwnedUUIDModelSerializer):
    def validate(self, attrs):
        # Keep old clients working without inventing precision for historical rows.
        if attrs.get('duration_seconds') is not None:
            attrs['duration_minutes'] = (attrs['duration_seconds'] + 30) // 60
        elif self.instance and attrs.get('duration_minutes', self.instance.duration_minutes) != self.instance.duration_minutes:
            attrs['duration_seconds'] = None
        return attrs

    class Meta:
        model = Workout
        fields = ['id', 'user', 'name', 'type', 'duration_minutes', 'duration_seconds',
                  'calories_burned', 'date', 'is_favorite']
        read_only_fields = ['user']


class ExerciseSerializer(serializers.ModelSerializer):
    workout = serializers.PrimaryKeyRelatedField(queryset=Workout.objects.none())

    def get_fields(self):
        fields = super().get_fields()
        request = self.context.get('request')
        if request and request.user.is_authenticated:
            fields['workout'].queryset = Workout.objects.filter(user=request.user)
        return fields

    class Meta:
        model = Exercise
        fields = ['id', 'name', 'sets', 'reps', 'workout']


class MealSerializer(ClientOwnedUUIDModelSerializer):
    class Meta:
        model = Meal
        fields = ['id', 'user', 'name', 'type', 'calories', 'protein',
                  'carbs', 'fat', 'date']
        read_only_fields = ['user']


class FitnessGoalSerializer(ClientOwnedUUIDModelSerializer):
    progress = serializers.ReadOnlyField()

    class Meta:
        model = FitnessGoal
        fields = ['id', 'user', 'title', 'goal_description', 'target_value',
                  'current_value', 'unit', 'type', 'start_date', 'end_date',
                  'is_completed', 'progress']
        read_only_fields = ['user']


class DailyActivitySerializer(ClientOwnedUUIDModelSerializer):
    class Meta:
        model = DailyActivity
        fields = ['id', 'user', 'date', 'steps', 'active_minutes',
                  'calories_burned', 'distance_kilometers']
        read_only_fields = ['user']


class RecoveryStatusSerializer(serializers.ModelSerializer):
    class Meta:
        model = RecoveryStatus
        fields = ['id', 'user', 'sleep_hours', 'hrv_score', 'mood',
                  'energy_level', 'workout_completed', 'recovery_score',
                  'recommendation', 'reasoning', 'tips', 'is_processed']
        read_only_fields = ['user', 'workout_completed', 'recovery_score',
                           'recommendation', 'is_processed']


class RecoveryRecommendationSerializer(serializers.ModelSerializer):
    class Meta:
        model = RecoveryRecommendation
        fields = ['id', 'user', 'workout', 'recommended_action', 'reason',
                  'confidence_score', 'tips', 'created_at']


class MealPlanSerializer(serializers.ModelSerializer):
    class Meta:
        model = MealPlan
        fields = ['id', 'user', 'day_of_week', 'target_calories',
                  'protein_grams', 'carbs_grams', 'fat_grams', 'meal_slots',
                  'created_at']


class MealRecipeSerializer(serializers.ModelSerializer):
    class Meta:
        model = MealRecipe
        fields = ['id', 'name', 'description', 'cuisine', 'calories',
                  'protein', 'carbs', 'fat', 'ingredients', 'instructions',
                  'prep_time_minutes', 'cook_time_minutes', 'servings',
                  'image', 'user_rating', 'is_featured', 'dietary_tags']


class DailyLogSerializer(serializers.ModelSerializer):
    class Meta:
        model = DailyLog
        fields = ['id', 'user', 'date', 'meals', 'missed_meals', 'notes',
                  'total_calories', 'total_protein', 'total_carbs', 'total_fat']


class MacroBurnSerializer(serializers.ModelSerializer):
    class Meta:
        model = MacroBurn
        fields = ['id', 'user', 'workout', 'calories_burned',
                  'protein_burned', 'carbs_burned', 'fat_burned', 'date']


class UserPreferencesSerializer(serializers.ModelSerializer):
    class Meta:
        model = UserPreferences
        fields = ['id', 'user', 'goal', 'height_inches', 'weight_kg',
                  'age', 'gender', 'preferred_cuisines', 'dietary_restrictions',
                  'disliked_foods', 'preferred_ingredients', 'budget_per_meal']


class InsightSerializer(serializers.ModelSerializer):
    class Meta:
        model = Insight
        fields = ['id', 'user', 'metric', 'title', 'message', 'value',
                  'trend', 'chart_data', 'actionable', 'confidence_score',
                  'is_relevant', 'created_at']


class GoalSerializer(serializers.ModelSerializer):
    progress = serializers.ReadOnlyField(source='percentage_complete')

    class Meta:
        model = Goal
        fields = ['id', 'user', 'title', 'description', 'metric',
                  'target_value', 'current_value', 'unit', 'status',
                  'target_date', 'streak_days', 'progress', 'created_at']


class WorkoutEffectivenessSerializer(serializers.ModelSerializer):
    class Meta:
        model = WorkoutEffectiveness
        fields = ['id', 'user', 'exercise_name', 'total_sets', 'total_reps',
                  'average_intensity', 'peak_weight', 'improvement_rate',
                  'last_performed']


class RecoveryCorrelationSerializer(serializers.ModelSerializer):
    class Meta:
        model = RecoveryCorrelation
        fields = ['id', 'user', 'workout', 'sleep_hours', 'hrv_score',
                  'performance_score', 'recovery_impact', 'created_at']


class UserSerializer(serializers.ModelSerializer):
    """Extended user serializer for API endpoints."""

    class Meta:
        model = User
        fields = ['id', 'username', 'first_name', 'last_name', 'email']
        read_only_fields = ['id', 'email']

# Phase 2 serializers are defined in focused modules and re-exported here
# for backwards-compatible imports used by the viewsets.
from .serializers_workouts import WorkoutPlanSerializer, ExerciseLibrarySerializer, WorkoutSessionSerializer  # noqa: E402,F401
from .serializers_social import (  # noqa: E402,F401
    FriendSerializer,
    ChallengeSerializer,
    ChallengeProgressSerializer,
    LeaderboardEntrySerializer,
    AchievementSerializer,
    AchievementRecordSerializer,
)
from .serializers_gamification import StreakSerializer, BadgeSerializer, BadgeUserSerializer  # noqa: E402,F401
