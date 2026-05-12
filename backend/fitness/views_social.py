from rest_framework import viewsets
from django.contrib.auth.models import User
from .models import Friend, Challenge, ChallengeProgress, LeaderboardEntry, Achievement, AchievementRecord
from .serializers import FriendSerializer, ChallengeSerializer, ChallengeProgressSerializer, \
    LeaderboardEntrySerializer, AchievementSerializer, AchievementRecordSerializer
from rest_framework.response import Response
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
        user = request.user
        friends = Friend.objects.filter(
            user=user,
            status='active'
        )
        
        return Response({
            'friends': [
                {
                    'id': str(friend.id),
                    'username': friend.friend.username,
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
        """Create challenge for authenticated user."""
        Challenge.objects.create(
            user=self.request.user,
            **serializer.validated_data
        )

    @action(detail=True, methods=['post'])
    def join(self, request, pk=None):
        """Join challenge."""
        challenge = self.get_object()
        
        participants = challenge.participants if isinstance(challenge.participants, list) else []
        participants.append(request.user.username)
        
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

    def perform_create(self, request):
        """Update or create progress."""
        challenge = request.data.get('challenge')
        progress = request.data.get('progress', {})
        
        current_progress = ChallengeProgress.objects.filter(
            challenge=challenge,
            user=request.user
        ).first()
        
        if current_progress:
            ChallengeProgress.objects.filter(id=current_progress.id).update(
                current_value=progress.get('value', current_progress.current_value),
                last_updated=request.created_at or timezone.now()
            )
        else:
            ChallengeProgress.objects.create(
                challenge=challenge,
                user=request.user,
                current_value=progress.get('value', 0),
                target_value=challenge.target_value if hasattr(challenge, 'target_value') else 100,
                last_updated=request.created_at or timezone.now()
            )
        
        return Response({
            'message': 'Progress updated'
        })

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
            challenge=challenge
        ).order_by('-score')[:limit]
        
        return Response({
            'challenge': challenge,
            'leaderboard': [
                {
                    'rank': e.rank,
                    'username': e.user.username,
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
        user = request.user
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
            user=request.user
        ).first()
        
        if existing:
            return Response({
                'error': 'Already claimed'
            }, status=400)
        
        Achievement.objects.create(
            user=request.user,
            name=achievement,
            criteria=request.data.get('criteria', {}),
            claimed_at=timezone.now()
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
        user = request.user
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
