from django.contrib import admin

from .models import DailyActivity, Exercise, FitnessGoal, Meal, Workout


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
