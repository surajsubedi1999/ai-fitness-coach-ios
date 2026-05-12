from django.contrib import admin

from .models import (
    Workout, Exercise, Meal, FitnessGoal, DailyActivity,
    RecoveryStatus, RecoveryRecommendation, MealPlan, MealRecipe,
    DailyLog, MacroBurn, UserPreferences, Insight, Goal,
    WorkoutEffectiveness, RecoveryCorrelation
)


class ExerciseInline(admin.TabularInline):
    model = Exercise
    extra = 0


@admin.register(Workout)
class WorkoutAdmin(admin.ModelAdmin):
    list_display = ["name", "type", "duration_minutes", "calories_burned", "date", "is_favorite"]
    list_filter = ["type", "is_favorite", "date"]
    search_fields = ["name"]
    inlines = [ExerciseInline]


@admin.register(Exercise)
class ExerciseAdmin(admin.ModelAdmin):
    list_display = ["name", "workout", "sets", "reps"]
    search_fields = ["name"]


@admin.register(Meal)
class MealAdmin(admin.ModelAdmin):
    list_display = ["name", "type", "calories", "protein", "carbs", "fat", "date"]
    list_filter = ["type", "date"]
    search_fields = ["name"]


@admin.register(FitnessGoal)
class FitnessGoalAdmin(admin.ModelAdmin):
    list_display = ["title", "type", "current_value", "target_value", "unit", "end_date", "is_completed"]
    list_filter = ["type", "is_completed", "end_date"]
    search_fields = ["title", "goal_description"]


@admin.register(DailyActivity)
class DailyActivityAdmin(admin.ModelAdmin):
    list_display = ["date", "steps", "active_minutes", "calories_burned", "distance_kilometers"]
    list_filter = ["date"]


@admin.register(RecoveryStatus)
class RecoveryStatusAdmin(admin.ModelAdmin):
    list_display = ["user", "workout_completed", "recovery_score", "recommendation"]
    list_filter = ["recommendation"]
    search_fields = ["reasoning"]


@admin.register(RecoveryRecommendation)
class RecoveryRecommendationAdmin(admin.ModelAdmin):
    list_display = ["user", "workout", "recommended_action", "confidence_score", "created_at"]
    list_filter = ["recommended_action"]
    search_fields = ["reason"]


@admin.register(MealPlan)
class MealPlanAdmin(admin.ModelAdmin):
    list_display = ["user", "day_of_week", "target_calories", "protein_grams", "created_at"]
    list_filter = ["day_of_week"]
    search_fields = ["name"]


@admin.register(MealRecipe)
class MealRecipeAdmin(admin.ModelAdmin):
    list_display = ["name", "cuisine", "calories", "user_rating", "is_featured"]
    list_filter = ["is_featured", "dietary_tags"]
    search_fields = ["name", "cuisine"]


@admin.register(DailyLog)
class DailyLogAdmin(admin.ModelAdmin):
    list_display = ["user", "date", "total_calories", "total_protein"]
    list_filter = ["date"]
    search_fields = ["notes"]


@admin.register(MacroBurn)
class MacroBurnAdmin(admin.ModelAdmin):
    list_display = ["user", "workout", "calories_burned", "date"]
    list_filter = ["date"]
    search_fields = ["name"]


@admin.register(UserPreferences)
class UserPreferencesAdmin(admin.ModelAdmin):
    list_display = ["user", "goal", "age", "gender"]
    list_filter = ["goal", "gender"]
    search_fields = ["user__username"]


@admin.register(Insight)
class InsightAdmin(admin.ModelAdmin):
    list_display = ["user", "metric", "title", "trend", "created_at"]
    list_filter = ["metric", "is_relevant"]
    search_fields = ["title", "actionable"]


@admin.register(Goal)
class GoalAdmin(admin.ModelAdmin):
    list_display = ["user", "title", "status", "streak_days", "percentage_complete"]
    list_filter = ["status"]
    search_fields = ["title"]


@admin.register(WorkoutEffectiveness)
class WorkoutEffectivenessAdmin(admin.ModelAdmin):
    list_display = ["user", "exercise_name", "average_intensity", "last_performed"]
    list_filter = ["exercise_name"]
    search_fields = ["exercise_name"]


@admin.register(RecoveryCorrelation)
class RecoveryCorrelationAdmin(admin.ModelAdmin):
    list_display = ["user", "sleep_hours", "hrv_score", "recovery_impact"]
    list_filter = ["recovery_impact"]
    search_fields = ["name"]
