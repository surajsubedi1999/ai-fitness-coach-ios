from rest_framework import serializers
from .models import WorkoutPlan, ExerciseLibrary, WorkoutSession


class ClientOwnedUUIDModelSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(read_only=True)

    def validate_workout_plan(self, plan):
        if plan and plan.user_id != self.context['request'].user.pk:
            raise serializers.ValidationError('Plan unavailable.')
        return plan

    def create(self, validated_data):
        return self.Meta.model.objects.create(**validated_data)


class WorkoutPlanSerializer(ClientOwnedUUIDModelSerializer):
    class Meta:
        model = WorkoutPlan
        fields = ['id', 'user', 'name', 'description', 'exercises_json',
                  'difficulty', 'duration_minutes', 'equipment_required',
                  'warmup_exercises', 'cooldown_exercises', 'tags',
                  'is_featured', 'created_at']
        read_only_fields = ['user']


class ExerciseLibrarySerializer(serializers.ModelSerializer):
    class Meta:
        model = ExerciseLibrary
        fields = ['id', 'name', 'category', 'instructions', 'video_url',
                  'images', 'progressions', 'regressions', 'equipment',
                  'equipment_alternatives', 'muscles_targeted', 'rpe_scale',
                  'modifications', 'common_mistakes', 'form_tips',
                  'difficulty', 'tags']
        read_only_fields = ['id']


class WorkoutSessionSerializer(ClientOwnedUUIDModelSerializer):
    workout_plan_name = serializers.ReadOnlyField(source='workout_plan.name')

    class Meta:
        model = WorkoutSession
        fields = ['id', 'user', 'workout_plan', 'workout_plan_name',
                  'exercises_completed', 'actual_sets', 'actual_reps',
                  'notes', 'date_completed', 'duration_minutes',
                  'rating', 'perceived_exhaustion', 'completion_rate']
        read_only_fields = ['user', 'date_completed']


class WorkoutGenerateSerializer(serializers.Serializer):
    """Serializer for workout generation requests."""
    goal = serializers.CharField(required=False)
    fitness_level = serializers.CharField(required=False)
    equipment = serializers.CharField(required=False)
    duration = serializers.IntegerField(required=False)
    location = serializers.CharField(required=False)
    energy = serializers.CharField(required=False)
    focus = serializers.ListField(child=serializers.CharField(), required=False)
    avoid = serializers.ListField(child=serializers.CharField(), required=False)


class WorkoutCompleteSerializer(serializers.Serializer):
    """Serializer for workout completion."""
    exercises = serializers.ListField(child=serializers.CharField(), required=False)
    sets = serializers.JSONField(required=False)
    reps = serializers.JSONField(required=False)
    notes = serializers.CharField(required=False, allow_blank=True)
    duration = serializers.IntegerField(required=False)
    rating = serializers.IntegerField(min_value=1, max_value=10, required=False)
    exhaustion = serializers.IntegerField(min_value=1, max_value=10, required=False)


class WorkoutHistoryQuerySerializer(serializers.Serializer):
    """Serializer for workout history queries."""
    limit = serializers.IntegerField(default=20)
