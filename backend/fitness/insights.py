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


class Insight(TimestampedModel):
    """AI-generated fitness insights and actionable recommendations."""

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
    """User fitness goals with tracking."""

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
    """Tracks which exercises work best for each user."""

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
    """Correlates recovery metrics with performance."""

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
