from rest_framework import viewsets
from rest_framework.decorators import action
from django.contrib.auth.models import User
from .models import Streak, Badge, BadgeUser, AchievementRecord
from .serializers import StreakSerializer, BadgeSerializer, BadgeUserSerializer, AchievementRecordSerializer
from rest_framework.response import Response
from django.db.models import Sum
from django.utils import timezone
from datetime import timedelta, date


class StreakViewSet(viewsets.ModelViewSet):
    """
    Streaks API

    Track and manage activity streaks.
    """
    queryset = Streak.objects.all()
    serializer_class = StreakSerializer
    permission_classes = []

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get'])
    def active(self, request):
        """Get active streaks."""
        user = request.user if request.user.is_authenticated else None
        active = Streak.objects.filter(
            user=user,
            ended_at__isnull=True
        )

        return Response({
            'streaks': [
                {
                    'id': str(s.id),
                    'activity_type': s.activity_type,
                    'consecutive_days': s.consecutive_days,
                    'started_at': s.started_at.strftime('%Y-%m-%d'),
                    'last_activity': s.last_activity.strftime('%Y-%m-%d %H:%M'),
                    'is_active': s.is_active
                }
                for s in active
            ]
        })

    @action(detail=False, methods=['post'])
    def extend(self, request):
        """Extend streak."""
        user = request.user if request.user.is_authenticated else None
        activity_type = request.data.get('type', 'workouts')

        # Check if user was active today
        today = date.today()
        last_streak = Streak.objects.filter(
            user=user,
            activity_type=activity_type,
            ended_at__isnull=True
        ).first()

        if last_streak and last_streak.consecutive_days == 1:
            last_streak.consecutive_days = 2
            last_streak.last_activity = timezone.now()
            last_streak.save()

            return Response({
                'message': 'Streak extended!',
                'streak_count': last_streak.consecutive_days
            })

        return Response({
            'message': 'Already active or streak > 1 day',
            'streak_count': last_streak.consecutive_days if last_streak else 0
        })

    @action(detail=False, methods=['get'])
    def all(self, request):
        """Get all streaks for user."""
        user = request.user if request.user.is_authenticated else None
        streaks = Streak.objects.filter(user=user)

        return Response({
            'streaks': [
                {
                    'id': str(s.id),
                    'activity_type': s.activity_type,
                    'consecutive_days': s.consecutive_days,
                    'started_at': s.started_at.strftime('%Y-%m-%d'),
                    'last_activity': s.last_activity.strftime('%Y-%m-%d %H:%M'),
                    'is_active': s.is_active
                }
                for s in streaks
            ]
        })


class BadgeViewSet(viewsets.ModelViewSet):
    """
    Badges API

    Manage badge definitions and claims.
    """
    queryset = Badge.objects.filter(is_active=True)
    serializer_class = BadgeSerializer
    permission_classes = []

    @action(detail=False, methods=['get'])
    def available(self, request):
        """Get available badges to claim."""
        badges = Badge.objects.filter(
            is_active=True
        )

        return Response({
            'badges': [
                {
                    'id': str(b.id),
                    'name': b.name,
                    'description': b.description,
                    'icon': b.icon,
                    'rarity': b.rarity,
                    'category': b.category,
                    'requirements': b.requirements,
                    'points_value': b.points_value
                }
                for b in badges
            ]
        })

    @action(detail=True, methods=['post'])
    def claim(self, request, pk=None):
        """Claim badge."""
        badge = self.get_object()
        user = request.user if request.user.is_authenticated else None

        existing = BadgeUser.objects.filter(
            user=user,
            badge=badge
        ).first()

        if existing:
            return Response({
                'error': 'Already claimed'
            }, status=400)

        # Check criteria
        criteria = badge.criteria
        required_streak = criteria.get('streak') if isinstance(criteria, dict) else None
        if required_streak:
            streak_count = Streak.objects.filter(
                user=user
            ).aggregate(count=Sum('consecutive_days'))['count'] or 0
            try:
                required_days = int(required_streak)
            except (TypeError, ValueError):
                required_days = badge.requirements
            if streak_count < required_days:
                return Response({
                    'error': f'Need {required_days} streak days'
                }, status=400)

        BadgeUser.objects.create(
            user=user,
            badge=badge,
        )

        return Response({
            'message': 'Badge claimed!',
            'badge': badge.name
        })

    @action(detail=False, methods=['get'])
    def earned(self, request):
        """Get earned badges for user."""
        user = request.user if request.user.is_authenticated else None
        earned = BadgeUser.objects.filter(user=user)

        return Response({
            'badges': [
                {
                    'id': str(b.id),
                    'name': b.badge.name,
                    'description': b.badge.description,
                    'icon': b.badge.icon,
                    'rarity': b.badge.rarity,
                    'earned_at': b.earned_at.strftime('%Y-%m-%d %H:%M')
                }
                for b in earned
            ]
        })

    @action(detail=True, methods=['get'])
    def details(self, request, pk=None):
        """Get badge details."""
        badge = self.get_object()

        return Response({
            'name': badge.name,
            'description': badge.description,
            'icon': badge.icon,
            'rarity': badge.rarity,
            'category': badge.category,
            'requirements': badge.requirements,
            'points_value': badge.points_value
        })


class BadgeUserViewSet(viewsets.ModelViewSet):
    """
    Badge User Relationships API

    Track badge ownership.
    """
    queryset = BadgeUser.objects.all()
    serializer_class = BadgeUserSerializer
    permission_classes = []

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset


class AchievementRecordViewSet(viewsets.ModelViewSet):
    """
    Achievement Records API

    Track all achievement records.
    """
    queryset = AchievementRecord.objects.all()
    serializer_class = AchievementRecordSerializer
    permission_classes = []

    @action(detail=False, methods=['get'])
    def recent(self, request):
        """Get recent achievements."""
        limit = request.query_params.get('limit', 10)
        records = AchievementRecord.objects.all()[:limit]

        return Response({
            'records': [
                {
                    'type': r.type,
                    'name': r.name,
                    'points': r.points,
                    'claimed_at': r.claimed_at.strftime('%Y-%m-%d %H:%M')
                }
                for r in records
            ]
        })

    @action(detail=True, methods=['get'])
    def details(self, request, pk=None):
        """Get achievement record details."""
        record = self.get_object()

        return Response({
            'type': record.type,
            'name': record.name,
            'details': record.details,
            'points': record.points
        })
