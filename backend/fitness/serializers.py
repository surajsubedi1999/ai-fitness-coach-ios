from rest_framework import serializers

from .models import DailyActivity, Exercise, FitnessGoal, Meal, Workout


class ExerciseSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)

    class Meta:
        model = Exercise
        fields = ["id", "workout", "name", "sets", "reps"]
        read_only_fields = []


class WorkoutSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)
    exercises = ExerciseSerializer(many=True, read_only=True)

    class Meta:
        model = Workout
        fields = [
            "id",
            "name",
            "type",
            "duration_minutes",
            "calories_burned",
            "date",
            "is_favorite",
            "exercises",
        ]
        read_only_fields = []


class MealSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)

    class Meta:
        model = Meal
        fields = [
            "id",
            "name",
            "type",
            "calories",
            "protein",
            "carbs",
            "fat",
            "date",
        ]
        read_only_fields = []


class FitnessGoalSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)
    progress = serializers.FloatField(read_only=True)

    class Meta:
        model = FitnessGoal
        fields = [
            "id",
            "title",
            "goal_description",
            "target_value",
            "current_value",
            "unit",
            "type",
            "start_date",
            "end_date",
            "is_completed",
            "progress",
        ]
        read_only_fields = ["progress"]


class DailyActivitySerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)

    class Meta:
        model = DailyActivity
        fields = [
            "id",
            "date",
            "steps",
            "active_minutes",
            "calories_burned",
            "distance_kilometers",
        ]
        read_only_fields = []
