from rest_framework import viewsets, status
from rest_framework.decorators import action
from django.contrib.auth.models import User
from .models import Friend, Challenge, ChallengeProgress, LeaderboardEntry, Achievement, AchievementRecord
from .serializers import FriendSerializer, ChallengeSerializer, ChallengeProgressSerializer, \
    LeaderboardEntrySerializer, AchievementSerializer, AchievementRecordSerializer
from rest_framework.response import Response
from django.utils import timezone
from datetime import timedelta


class FriendViewSet(viewsets.ModelViewSet):
    """
    Friends API

    Manage friend connections.
    """
    queryset = Friend.objects.all()
    serializer_class = FriendSerializer
    permission_classes = []

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get'])
    def list_friends(self, request):
        """Get friend list."""
        user = request.user if request.user.is_authenticated else None
        friends = Friend.objects.filter(
            user=user,
            status='active'
        )

        return Response({
            'friends': [
                {
                    'id': str(friend.id),
                    'username': friend.friend.username if friend.friend else 'Unknown',
                    'last_active': friend.last_active.strftime('%Y-%m-%d %H:%M')
                }
                for friend in friends
            ]
        })

    @action(detail=True, methods=['delete'])
    def unfriend(self, request, pk=None):
        """Remove friend."""
        friend = self.get_object()
        friend.status = 'removed'
        friend.save()

        return Response({
            'message': 'Friend removed'
        })


class ChallengeViewSet(viewsets.ModelViewSet):
    """
    Challenges API

    Create and join social fitness challenges.
    """
    queryset = Challenge.objects.all()
    serializer_class = ChallengeSerializer
    permission_classes = []

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        """Create challenge for authenticated user when available."""
        user = self.request.user if self.request.user.is_authenticated else None
        serializer.save(user=user)

    @action(detail=True, methods=['post'])
    def join(self, request, pk=None):
        """Join challenge."""
        challenge = self.get_object()

        participants = challenge.participants if isinstance(challenge.participants, list) else []
        username = request.user.username if request.user.is_authenticated else 'guest'
        if username not in participants:
            participants.append(username)

        Challenge.objects.filter(id=pk).update(participants=participants)

        return Response({
            'message': f'Joined challenge {challenge.name}',
            'challenge': challenge
        })

    @action(detail=True, methods=['get'])
    def activity(self, request, pk=None):
        """Get challenge progress and activity."""
        challenge = self.get_object()

        return Response({
            'challenge': challenge.name,
            'participants': challenge.participants,
            'progress': challenge.progress,
            'target': challenge.target_value,
            'completion_rate': float(challenge.completion_rate)
        })


class ChallengeProgressViewSet(viewsets.ModelViewSet):
    """
    Challenge Progress API

    Track individual progress in challenges.
    """
    queryset = ChallengeProgress.objects.all()
    serializer_class = ChallengeProgressSerializer
    permission_classes = []

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def create(self, request, *args, **kwargs):
        """Update or create progress."""
        challenge_id = request.data.get('challenge')
        progress = request.data.get('progress', {})
        user = request.user if request.user.is_authenticated else None
        try:
            challenge = Challenge.objects.get(id=challenge_id)
        except (Challenge.DoesNotExist, ValueError, TypeError):
            return Response({'error': 'Valid challenge id is required'}, status=status.HTTP_400_BAD_REQUEST)

        current_progress = ChallengeProgress.objects.filter(
            challenge=challenge,
            user=user,
        ).first()

        value = progress.get('value', request.data.get('value', 0))
        if current_progress:
            current_progress.current_value = value
            current_progress.last_updated = timezone.now()
            current_progress.is_completed = bool(progress.get('completed', request.data.get('completed', False)))
            current_progress.save()
            instance = current_progress
        else:
            instance = ChallengeProgress.objects.create(
                challenge=challenge,
                user=user,
                current_value=value,
                target_value=challenge.target_value,
                last_updated=timezone.now(),
                is_completed=bool(progress.get('completed', request.data.get('completed', False))),
            )

        return Response({
            'message': 'Progress updated',
            'progress': ChallengeProgressSerializer(instance).data,
        }, status=status.HTTP_200_OK)

    @action(detail=True, methods=['get'])
    def rank(self, request, pk=None):
        """Get rank in challenge."""
        progress = self.get_object()

        rankings = LeaderboardEntry.objects.filter(
            challenge=progress.challenge,
            score__gte=progress.current_value
        ).count()

        return Response({
            'rank': rankings + 1,
            'score': float(progress.current_value)
        })


class LeaderboardViewSet(viewsets.ModelViewSet):
    """
    Leaderboard API

    Get challenge rankings.
    """
    queryset = LeaderboardEntry.objects.all()
    serializer_class = LeaderboardEntrySerializer
    permission_classes = []

    @action(detail=False, methods=['get'])
    def challenge(self, request):
        """Get leaderboard for specific challenge."""
        challenge = request.query_params.get('challenge')
        limit = request.query_params.get('limit', 10)

        entries = LeaderboardEntry.objects.filter(
            challenge_id=challenge
        ).order_by('-score')[:int(limit)]

        return Response({
            'challenge': challenge,
            'leaderboard': [
                {
                    'rank': e.rank,
                    'username': e.user.username if e.user else 'Anonymous',
                    'score': float(e.score),
                    'points_earned': e.points_earned
                }
                for e in entries
            ]
        })


class AchievementViewSet(viewsets.ModelViewSet):
    """
    Achievements API

    Track and manage achievements/badges.
    """
    queryset = Achievement.objects.all()
    serializer_class = AchievementSerializer
    permission_classes = []

    @action(detail=False, methods=['get'])
    def owned(self, request):
        """Get earned achievements."""
        user = request.user if request.user.is_authenticated else None
        owned = Achievement.objects.filter(user=user)

        return Response({
            'achievements': [
                {
                    'id': str(a.id),
                    'name': a.name,
                    'description': a.description,
                    'icon': a.icon,
                    'rarity': a.rarity,
                    'claimed_at': a.claimed_at.strftime('%Y-%m-%d %H:%M')
                }
                for a in owned
            ]
        })

    @action(detail=False, methods=['post'])
    def claim(self, request):
        """Claim achievement."""
        achievement = request.data.get('achievement')

        existing = Achievement.objects.filter(
            name=achievement,
            user=request.user if request.user.is_authenticated else None
        ).first()

        if existing:
            return Response({
                'error': 'Already claimed'
            }, status=400)

        Achievement.objects.create(
            user=request.user if request.user.is_authenticated else None,
            name=achievement,
            description=request.data.get('description', f'Achievement claimed: {achievement}'),
            icon=request.data.get('icon', 'star.fill'),
            rarity=request.data.get('rarity', 'common'),
            category=request.data.get('category', 'fitness'),
            criteria=request.data.get('criteria', {}),
        )

        return Response({
            'message': 'Achievement claimed!',
            'achievement': achievement
        })

    @action(detail=True, methods=['get'])
    def details(self, request, pk=None):
        """Get achievement details."""
        achievement = self.get_object()

        return Response({
            'name': achievement.name,
            'description': achievement.description,
            'icon': achievement.icon,
            'rarity': achievement.rarity,
            'category': achievement.category,
            'claimed_at': achievement.claimed_at.strftime('%Y-%m-%d %H:%M')
        })


class AchievementRecordViewSet(viewsets.ModelViewSet):
    """
    Achievement Records API

    Track all achievement records.
    """
    queryset = AchievementRecord.objects.all()
    serializer_class = AchievementRecordSerializer
    permission_classes = []

    @action(detail=False, methods=['get'])
    def user(self, request):
        """Get all achievements for user."""
        user = request.user if request.user.is_authenticated else None
        records = AchievementRecord.objects.filter(user=user)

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
            'points': record.points,
            'claimed_at': record.claimed_at.strftime('%Y-%m-%d %H:%M')
        })
