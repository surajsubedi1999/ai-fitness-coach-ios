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
        return f"{self.user.username} - {self.activity_type} streak: {self.consecutive_days} days"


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
        return f"{self.user.username} - {self.badge.name}"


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
        return f"{self.user.username} - {self.name}"
