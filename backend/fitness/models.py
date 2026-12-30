import uuid

from django.conf import settings
from django.db import models
from django.utils import timezone
from datetime import timedelta


class TimestampedModel(models.Model):
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        abstract = True




def one_week_from_now():
    return timezone.now() + timedelta(weeks=1)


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


class DeviceSession(models.Model):
    digest = models.CharField(primary_key=True, max_length=64)
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    expires_at = models.DateTimeField()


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
    duration_seconds = models.PositiveIntegerField(null=True, blank=True)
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


# Phase 2 advanced workout, social, and gamification models.
class WorkoutPlan(TimestampedModel):
    """Personalized workout plans generated by AI or templates."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='workout_plans',
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    exercises_json = models.JSONField(default=list)
    difficulty = models.CharField(max_length=20, default='intermediate')
    duration_minutes = models.PositiveIntegerField(default=45)
    equipment_required = models.CharField(max_length=200, default='bodyweight')
    warmup_exercises = models.JSONField(default=list)
    cooldown_exercises = models.JSONField(default=list)
    tags = models.JSONField(default=list)
    is_featured = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return self.name


class ExerciseLibrary(TimestampedModel):
    """Library of exercises with video demos and instructions."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=200)
    category = models.CharField(max_length=50, default='strength')
    instructions = models.TextField()
    video_url = models.URLField(blank=True, null=True)
    images = models.JSONField(default=list)
    progressions = models.JSONField(default=list)  # Harder variations
    regressions = models.JSONField(default=list)   # Easier variations
    equipment = models.CharField(max_length=200, default='bodyweight')
    equipment_alternatives = models.JSONField(default=list)
    muscles_targeted = models.JSONField(default=list)
    rpe_scale = models.CharField(max_length=10, default='5-10')
    modifications = models.JSONField(default=list)
    common_mistakes = models.JSONField(default=list)
    form_tips = models.JSONField(default=list)
    difficulty = models.CharField(max_length=20, default='intermediate')
    tags = models.JSONField(default=list)

    class Meta:
        ordering = ['category', 'name']

    def __str__(self):
        return self.name


class WorkoutSession(TimestampedModel):
    """Completed workout sessions."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='workout_sessions',
        null=True,
        blank=True,
    )
    workout_plan = models.ForeignKey(
        WorkoutPlan,
        on_delete=models.SET_NULL,
        related_name='sessions',
        null=True,
        blank=True,
    )
    exercises_completed = models.JSONField(default=list)
    actual_sets = models.JSONField(default=list)
    actual_reps = models.JSONField(default=list)
    notes = models.TextField(blank=True)
    date_completed = models.DateTimeField(default=timezone.now)
    duration_minutes = models.PositiveIntegerField(default=0)
    rating = models.PositiveSmallIntegerField(default=5)
    energy_level = models.CharField(max_length=20, default='medium')
    perceived_exhaustion = models.PositiveSmallIntegerField(default=5)

    class Meta:
        ordering = ['-date_completed']

    @property
    def completion_rate(self):
        if not self.exercises_completed:
            return 0
        planned_exercises = len(self.workout_plan.exercises_json) if self.workout_plan else 1
        return min(float(len(self.exercises_completed) / planned_exercises) * 100, 100)

    def __str__(self):
        return f"Workout session for {self.user} on {self.date_completed}"

class Friend(TimestampedModel):
    """Friend connections."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='friends',
        null=True,
        blank=True,
    )
    friend = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='friend_requests',
        null=True,
        blank=True,
    )
    joined_at = models.DateTimeField(auto_now_add=True)
    last_active = models.DateTimeField(default=timezone.now)
    status = models.CharField(max_length=20, default='active')

    class Meta:
        unique_together = ['user', 'friend']
        ordering = ['-last_active']

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.friend or 'Unknown friend'}"


class Challenge(TimestampedModel):
    """Social fitness challenges."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='challenges',
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=200)
    description = models.TextField()
    goal_type = models.CharField(max_length=50, default='workouts')
    goal_target = models.CharField(max_length=50, default='total_workouts')
    target_value = models.DecimalField(max_digits=10, decimal_places=2)
    start_date = models.DateTimeField(default=timezone.now)
    end_date = models.DateTimeField(default=one_week_from_now)
    participants = models.JSONField(default=list)
    status = models.CharField(max_length=20, default='active')
    image = models.URLField(blank=True, null=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-start_date']

    @property
    def progress(self):
        if self.goal_target == 'total_workouts':
            current = len([p for p in self.participants if p.get('completed', False)])
        elif self.goal_target == 'calories':
            current = sum(p.get('calories', 0) for p in self.participants)
        elif self.goal_target == 'weight':
            current = sum(p.get('weight_lost', 0) for p in self.participants)
        return current

    @property
    def completion_rate(self):
        if not self.participants:
            return 0
        return min(float(len([p for p in self.participants if p.get('completed', False)]) / len(self.participants)) * 100, 100)

    def __str__(self):
        return self.name


class ChallengeProgress(TimestampedModel):
    """Individual progress within challenges."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    challenge = models.ForeignKey(
        Challenge,
        on_delete=models.CASCADE,
        related_name='progress',
        null=True,
        blank=True,
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='challenge_progress',
        null=True,
        blank=True,
    )
    current_value = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    target_value = models.DecimalField(max_digits=10, decimal_places=2, default=100)
    streak_days = models.PositiveIntegerField(default=0)
    last_updated = models.DateTimeField(default=timezone.now)
    is_completed = models.BooleanField(default=False)

    class Meta:
        unique_together = ['challenge', 'user']
        ordering = ['-last_updated']

    @property
    def percentage_complete(self):
        if self.target_value <= 0:
            return 0
        return min(float(self.current_value / self.target_value) * 100, 100)

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.challenge.name if self.challenge else 'Unknown challenge'}"


class LeaderboardEntry(TimestampedModel):
    """Leaderboard rankings for challenges."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    challenge = models.ForeignKey(
        Challenge,
        on_delete=models.CASCADE,
        related_name='rankings',
        null=True,
        blank=True,
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='rankings',
        null=True,
        blank=True,
    )
    score = models.DecimalField(max_digits=10, decimal_places=2)
    rank = models.PositiveIntegerField(default=0)
    points_earned = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-score']

    def __str__(self):
        return f"{self.user or 'Anonymous'} - Rank {self.rank}"


class Achievement(TimestampedModel):
    """Achievements and badges."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='achievements',
        null=True,
        blank=True,
    )
    name = models.CharField(max_length=100)
    description = models.TextField()
    icon = models.CharField(max_length=50)
    rarity = models.CharField(max_length=20, default='common')
    category = models.CharField(max_length=50, default='fitness')
    criteria = models.JSONField(default=dict)
    claimed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ['user', 'name']
        ordering = ['-claimed_at']

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.name}"

class Streak(TimestampedModel):
    """Activity streaks."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='streaks',
        null=True,
        blank=True,
    )
    activity_type = models.CharField(max_length=50, default='workouts')
    started_at = models.DateTimeField(default=timezone.now)
    ended_at = models.DateTimeField(null=True, blank=True)
    consecutive_days = models.PositiveIntegerField(default=1)
    last_activity = models.DateTimeField(default=timezone.now)

    class Meta:
        unique_together = ['user', 'activity_type', 'started_at']
        ordering = ['-consecutive_days']

    @property
    def is_active(self):
        return self.ended_at is None

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.activity_type} streak: {self.consecutive_days} days"


class Badge(TimestampedModel):
    """Badges and achievements definitions."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=100)
    description = models.TextField()
    icon = models.CharField(max_length=50)
    rarity = models.CharField(max_length=20, default='common')  # common, uncommon, rare, epic, legendary
    category = models.CharField(max_length=50, default='fitness')
    criteria = models.JSONField(default=dict)
    requirements = models.PositiveIntegerField(default=0)
    points_value = models.PositiveIntegerField(default=0)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-points_value']

    def __str__(self):
        return self.name


class BadgeUser(TimestampedModel):
    """User-badge relationships."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='badges',
        null=True,
        blank=True,
    )
    badge = models.ForeignKey(
        Badge,
        on_delete=models.CASCADE,
        related_name='owners',
        null=True,
        blank=True,
    )
    earned_at = models.DateTimeField(auto_now_add=True)
    notes = models.TextField(blank=True)

    class Meta:
        unique_together = ['user', 'badge']
        ordering = ['-earned_at']

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.badge.name if self.badge else 'Unknown badge'}"


class AchievementRecord(TimestampedModel):
    """Achievement records for tracking."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='achievement_records',
        null=True,
        blank=True,
    )
    type = models.CharField(max_length=50, default='achievement')
    name = models.CharField(max_length=100)
    details = models.JSONField(default=dict)
    points = models.PositiveIntegerField(default=0)
    claimed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-claimed_at']

    def __str__(self):
        return f"{self.user or 'Anonymous'} - {self.name}"

class AIChatMessage(TimestampedModel):
    """Persisted AI Coach chat messages so conversations survive app reinstalls."""

    ROLE_CHOICES = [
        ('user', 'User'),
        ('assistant', 'Assistant'),
        ('system', 'System'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='ai_chat_messages',
    )
    role = models.CharField(max_length=20, choices=ROLE_CHOICES)
    content = models.TextField()
    data_snapshot = models.JSONField(default=dict, blank=True)
    model = models.CharField(max_length=80, default='qwen3.5:latest')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at']

    def __str__(self):
        return f"{self.user} {self.role}: {self.content[:40]}"
