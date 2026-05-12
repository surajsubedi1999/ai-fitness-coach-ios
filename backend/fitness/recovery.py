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


class RecoveryStatus(TimestampedModel):
    """Tracks user recovery status and recommendations."""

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
        choices=RECOVERY_STATUS_CHOICES,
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
    """AI-generated recovery recommendations."""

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
