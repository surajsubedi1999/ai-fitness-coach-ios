import uuid
from decimal import Decimal
from django.conf import settings
from django.db import models
from django.utils import timezone
from datetime import timedelta


class TimestampedModel(models.Model):
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        abstract = True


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
        return f"{self.user.username} - {self.friend.username}"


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
    end_date = models.DateTimeField(default=timezone.now() + timedelta(weeks=1))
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
        return f"{self.user.username} - {self.challenge.name}"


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
        return f"{self.user.username} - Rank {self.rank}"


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
        return f"{self.user.username} - {self.name}"
