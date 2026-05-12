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


class RecoveryStatus(TimestampedModel):
    RECOVERY_STATUS_CHOICES = [
        ('rest_day', 'Rest Day', 0),
        ('light_mobility', 'Light Mobility', 40),
        ('normal_training', 'Normal Training', 60),
        ('increase_intensity', 'Increase Intensity', 80),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='recovery_status',
        null=True,
        blank=True,
    )
    sleep_hours = models.DecimalField(max_digits=4, decimal_places=1, default=8.0)
    hrv_score = models.DecimalField(max_digits=4, decimal_places=1, default=70.0)
    mood = models.CharField(max_length=50, default='neutral')
    energy_level = models.DecimalField(max_digits=3, decimal_places=1, default=7.0)
    workout_completed = models.ForeignKey(
        'Workout',
        on_delete=models.SET_NULL,
        related_name='recovery_logs',
        null=True,
        blank=True,
    )
    recovery_score = models.DecimalField(max_digits=4, decimal_places=1, default=75.0)
    recommendation = models.CharField(
        max_length=30,
        default='normal_training',
    )
    reasoning = models.TextField(blank=True)
    tips = models.JSONField(default=list)
    is_processed = models.BooleanField(default=False)

    class Meta:
        ordering = ['-created_at']
        unique_together = ['user', 'workout_completed', 'created_at']

    def __str__(self):
        return f"Recovery for {self.user} - Score: {self.recovery_score}"


class RecoveryRecommendation(TimestampedModel):
    ACTION_CHOICES = [
        ('rest_day', 'Rest Day'),
        ('light_mobility', 'Light Mobility'),
        ('normal_training', 'Normal Training'),
        ('increase_intensity', 'Increase Intensity'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='recovery_recommendations',
        null=True,
        blank=True,
    )
    workout = models.ForeignKey(
        'Workout',
        on_delete=models.CASCADE,
        related_name='recommendations',
        null=True,
        blank=True,
    )
    recommended_action = models.CharField(
        max_length=30,
        choices=ACTION_CHOICES,
        default='normal_training',
    )
    reason = models.TextField()
    confidence_score = models.DecimalField(max_digits=3, decimal_places=2, default=0.8)
    tips = models.JSONField(default=list)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"Recovery Rec for {self.user} - {self.recommended_action}"


class MealPlan(TimestampedModel):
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
    image = models.FileField(upload_to='recipes/', null=True, blank=True)
    user_rating = models.DecimalField(max_digits=3, decimal_places=1, default=0)
    is_featured = models.BooleanField(default=False)
    dietary_tags = models.JSONField(default=list)

    class Meta:
        ordering = ['-user_rating', 'name']

    def __str__(self):
        return self.name


class DailyLog(TimestampedModel):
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


class Insight(TimestampedModel):
    METRIC_CHOICES = [
        ('strength', 'Strength'),
        ('endurance', 'Endurance'),
        ('recovery', 'Recovery'),
        ('consistency', 'Consistency'),
        ('technique', 'Technique'),
        ('motivation', 'Motivation'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='insights',
        null=True,
        blank=True,
    )
    metric = models.CharField(max_length=20, choices=METRIC_CHOICES, default='strength')
    title = models.CharField(max_length=120)
    message = models.TextField()
    value = models.DecimalField(max_digits=8, decimal_places=2)
    trend = models.CharField(max_length=20, default='stable')
    chart_data = models.JSONField(default=list)
    actionable = models.TextField()
    confidence_score = models.DecimalField(max_digits=3, decimal_places=2, default=0.8)
    is_relevant = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"Insight for {self.user} - {self.title}"


class Goal(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='goals',
        null=True,
        blank=True,
    )
    title = models.CharField(max_length=120)
    description = models.TextField(blank=True)
    metric = models.CharField(max_length=20, default='strength')
    target_value = models.DecimalField(max_digits=10, decimal_places=2)
    current_value = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    unit = models.CharField(max_length=40, default='kg')
    status = models.CharField(max_length=20, default='in_progress')
    target_date = models.DateTimeField(null=True, blank=True)
    streak_days = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ['user', 'title']
        ordering = ['-streak_days', '-created_at']

    @property
    def percentage_complete(self):
        if self.target_value <= 0:
            return 0
        return min(float(self.current_value / self.target_value) * 100, 100)

    def __str__(self):
        return f"Goal for {self.user}: {self.title}"


class WorkoutEffectiveness(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='workout_effectiveness',
        null=True,
        blank=True,
    )
    exercise_name = models.CharField(max_length=120)
    total_sets = models.PositiveIntegerField(default=0)
    total_reps = models.PositiveIntegerField(default=0)
    average_intensity = models.DecimalField(max_digits=5, decimal_places=1, default=0)
    peak_weight = models.DecimalField(max_digits=6, decimal_places=1, default=0)
    improvement_rate = models.DecimalField(max_digits=5, decimal_places=2, default=0)
    last_performed = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ['user', 'exercise_name']
        ordering = ['-last_performed']

    def __str__(self):
        return f"Effectiveness: {self.exercise_name} for {self.user}"


class RecoveryCorrelation(TimestampedModel):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='recovery_correlations',
        null=True,
        blank=True,
    )
    workout = models.ForeignKey(
        'Workout',
        on_delete=models.CASCADE,
        related_name='recovery_correlations',
        null=True,
        blank=True,
    )
    sleep_hours = models.DecimalField(max_digits=3, decimal_places=1)
    hrv_score = models.DecimalField(max_digits=4, decimal_places=1)
    performance_score = models.DecimalField(max_digits=6, decimal_places=1)
    recovery_impact = models.CharField(max_length=50, default='neutral')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"Recovery Correlation for {self.user}"
