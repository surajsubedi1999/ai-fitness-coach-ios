from rest_framework import serializers

from .models import DailyActivity, Exercise, FitnessGoal, Meal, Workout


class ExerciseSerializer(serializers.ModelSerializer):
    class Meta:
        model = Exercise
        fields = ["id", "workout", "name", "sets", "reps", "created_at", "updated_at"]
        read_only_fields = ["created_at", "updated_at"]


class WorkoutSerializer(serializers.ModelSerializer):
    exercises = ExerciseSerializer(many=True, read_only=True)

    class Meta:
        model = Workout
        fields = [
            "id",
            "user",
            "name",
            "type",
            "duration_minutes",
            "calories_burned",
            "date",
            "is_favorite",
            "exercises",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["created_at", "updated_at"]


class MealSerializer(serializers.ModelSerializer):
    class Meta:
        model = Meal
        fields = [
            "id",
            "user",
            "name",
            "type",
            "calories",
            "protein",
            "carbs",
            "fat",
            "date",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["created_at", "updated_at"]


class FitnessGoalSerializer(serializers.ModelSerializer):
    progress = serializers.FloatField(read_only=True)

    class Meta:
        model = FitnessGoal
        fields = [
            "id",
            "user",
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
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["progress", "created_at", "updated_at"]


class DailyActivitySerializer(serializers.ModelSerializer):
    class Meta:
        model = DailyActivity
        fields = [
            "id",
            "user",
            "date",
            "steps",
            "active_minutes",
            "calories_burned",
            "distance_kilometers",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["created_at", "updated_at"]
