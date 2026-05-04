import uuid

from django.conf import settings
from django.db import models
from django.utils import timezone


class TimestampedModel(models.Model):
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        abstract = True


class WorkoutType(models.TextChoices):
    STRENGTH = "Strength", "Strength"
    CARDIO = "Cardio", "Cardio"
    YOGA = "Yoga", "Yoga"
    HIIT = "HIIT", "HIIT"
    MOBILITY = "Mobility", "Mobility"


class MealType(models.TextChoices):
    BREAKFAST = "Breakfast", "Breakfast"
    LUNCH = "Lunch", "Lunch"
    DINNER = "Dinner", "Dinner"
    SNACK = "Snack", "Snack"
    OTHER = "Other", "Other"


class GoalType(models.TextChoices):
    FITNESS = "Fitness", "Fitness"
    WEIGHT_LOSS = "Weight Loss", "Weight Loss"
    ENDURANCE = "Endurance", "Endurance"
    NUTRITION = "Nutrition", "Nutrition"


class Workout(TimestampedModel):
    """Matches FitnessDailySwiftUI/Models/Workout.swift."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="workouts",
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=120)
    type = models.CharField(max_length=20, choices=WorkoutType.choices, default=WorkoutType.STRENGTH)
    duration_minutes = models.PositiveIntegerField()
    calories_burned = models.PositiveIntegerField(default=0)
    date = models.DateTimeField(default=timezone.now)
    is_favorite = models.BooleanField(default=False)

    class Meta:
        ordering = ["-date", "name"]

    def __str__(self):
        return self.name


class Exercise(TimestampedModel):
    """Matches Exercise.swift and can optionally belong to a workout."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    workout = models.ForeignKey(
        Workout,
        on_delete=models.CASCADE,
        related_name="exercises",
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=120)
    sets = models.PositiveIntegerField(default=1)
    reps = models.PositiveIntegerField(default=1)

    class Meta:
        ordering = ["name"]

    def __str__(self):
        return self.name


class Meal(TimestampedModel):
    """Matches FitnessDailySwiftUI/Models/Meal.swift."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="meals",
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=120)
    type = models.CharField(max_length=20, choices=MealType.choices, default=MealType.OTHER)
    calories = models.PositiveIntegerField(default=0)
    protein = models.DecimalField(max_digits=7, decimal_places=2, default=0)
    carbs = models.DecimalField(max_digits=7, decimal_places=2, default=0)
    fat = models.DecimalField(max_digits=7, decimal_places=2, default=0)
    date = models.DateTimeField(default=timezone.now)

    class Meta:
        ordering = ["-date", "name"]

    def __str__(self):
        return self.name


class FitnessGoal(TimestampedModel):
    """Matches FitnessDailySwiftUI/Models/FitnessGoal.swift."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="fitness_goals",
        null=True,
        blank=True,
    )
    title = models.CharField(max_length=160)
    goal_description = models.TextField(blank=True)
    target_value = models.DecimalField(max_digits=10, decimal_places=2)
    current_value = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    unit = models.CharField(max_length=40)
    type = models.CharField(max_length=20, choices=GoalType.choices, default=GoalType.FITNESS)
    start_date = models.DateTimeField(default=timezone.now)
    end_date = models.DateTimeField()
    is_completed = models.BooleanField(default=False)

    class Meta:
        ordering = ["is_completed", "end_date", "title"]

    @property
    def progress(self):
        if self.target_value <= 0:
            return 0
        return min(float(self.current_value / self.target_value), 1)

    def __str__(self):
        return self.title


class DailyActivity(TimestampedModel):
    """Matches FitnessDailySwiftUI/Models/DailyActivity.swift."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="daily_activities",
        null=True,
        blank=True,
    )
    date = models.DateField(default=timezone.localdate)
    steps = models.PositiveIntegerField(default=0)
    active_minutes = models.PositiveIntegerField(default=0)
    calories_burned = models.PositiveIntegerField(default=0)
    distance_kilometers = models.DecimalField(max_digits=7, decimal_places=2, default=0)

    class Meta:
        ordering = ["-date"]
        constraints = [
            models.UniqueConstraint(fields=["user", "date"], name="unique_daily_activity_per_user_date"),
        ]

    def __str__(self):
        return f"Activity for {self.date}"
