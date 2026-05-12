import uuid
from decimal import Decimal
from django.conf import settings
from django.db import models
from django.utils import timezone


class TimestampedModel(models.Model):
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        abstract = True


class MealPlan(TimestampedModel):
    """Weekly meal planning based on user goals and preferences."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='meal_plans',
        null=True,
        blank=True,
    )
    day_of_week = models.CharField(max_length=10, default='Monday')
    target_calories = models.PositiveIntegerField(default=2000)
    protein_grams = models.DecimalField(max_digits=6, decimal_places=1, default=150)
    carbs_grams = models.DecimalField(max_digits=6, decimal_places=1, default=200)
    fat_grams = models.DecimalField(max_digits=6, decimal_places=1, default=65)
    meal_slots = models.JSONField(default=list)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ['user', 'day_of_week', 'created_at']
        ordering = ['-created_at']

    def __str__(self):
        return f"Meal Plan for {self.user} - {self.day_of_week}"


class MealRecipe(TimestampedModel):
    """Database of recipes for meal planning."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=120)
    description = models.TextField()
    cuisine = models.CharField(max_length=50, default='American')
    calories = models.PositiveIntegerField(default=0)
    protein = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    carbs = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    fat = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    ingredients = models.JSONField(default=list)
    instructions = models.TextField()
    prep_time_minutes = models.PositiveIntegerField(default=15)
    cook_time_minutes = models.PositiveIntegerField(default=30)
    servings = models.PositiveIntegerField(default=1)
    image = models.ImageField(upload_to='recipes/', null=True, blank=True)
    user_rating = models.DecimalField(max_digits=3, decimal_places=1, default=0)
    is_featured = models.BooleanField(default=False)
    dietary_tags = models.JSONField(default=list)

    class Meta:
        ordering = ['-user_rating', 'name']

    def __str__(self):
        return self.name


class DailyLog(TimestampedModel):
    """User's daily meal logging."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='daily_logs',
        null=True,
        blank=True,
    )
    date = models.DateField(default=timezone.localdate)
    meals = models.JSONField(default=list)
    missed_meals = models.JSONField(default=list)
    notes = models.TextField(blank=True)
    total_calories = models.PositiveIntegerField(default=0)
    total_protein = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    total_carbs = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    total_fat = models.DecimalField(max_digits=6, decimal_places=1, default=0)

    class Meta:
        unique_together = ['user', 'date']
        ordering = ['-date']

    def __str__(self):
        return f"Daily Log for {self.user} on {self.date}"


class MacroBurn(TimestampedModel):
    """Tracks macros burned from workouts."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='macro_burns',
        null=True,
        blank=True,
    )
    workout = models.ForeignKey(
        'Workout',
        on_delete=models.CASCADE,
        related_name='macro_burns',
        null=True,
        blank=True,
    )
    calories_burned = models.PositiveIntegerField(default=0)
    protein_burned = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    carbs_burned = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    fat_burned = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    date = models.DateTimeField(default=timezone.now)

    class Meta:
        ordering = ['-date']

    def __str__(self):
        return f"Macro Burn for {self.user} - {self.calories_burned} cal"


class UserPreferences(TimestampedModel):
    """User dietary preferences and restrictions."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='preferences',
    )
    goal = models.CharField(max_length=20, default='maintain')
    height_inches = models.DecimalField(max_digits=5, decimal_places=1)
    weight_kg = models.DecimalField(max_digits=6, decimal_places=1)
    age = models.PositiveIntegerField()
    gender = models.CharField(max_length=10)
    preferred_cuisines = models.JSONField(default=list)
    dietary_restrictions = models.JSONField(default=list)
    disliked_foods = models.JSONField(default=list)
    preferred_ingredients = models.JSONField(default=list)
    budget_per_meal = models.DecimalField(max_digits=6, decimal_places=2, default=5.00)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"Preferences for {self.user}"
