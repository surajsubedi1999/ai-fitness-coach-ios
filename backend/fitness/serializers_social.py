from rest_framework import serializers
from django.contrib.auth.models import User
from .models import Friend, Challenge, ChallengeProgress, LeaderboardEntry, Achievement, AchievementRecord


class FriendSerializer(serializers.ModelSerializer):
    friend_username = serializers.ReadOnlyField(source='friend__username')
    user_username = serializers.ReadOnlyField(source='user__username')
    
    class Meta:
        model = Friend
        fields = ['id', 'user', 'friend', 'friend_username', 'user_username',
                  'joined_at', 'last_active', 'status']
        read_only_fields = ['id']


class ChallengeSerializer(serializers.ModelSerializer):
    created_by = serializers.ReadOnlyField(source='user__username')
    
    class Meta:
        model = Challenge
        fields = ['id', 'user', 'name', 'description', 'goal_type', 'goal_target',
                  'target_value', 'start_date', 'end_date', 'participants',
                  'status', 'image', 'created_by', 'created_at']
        read_only_fields = ['id', 'image']


class ChallengeProgressSerializer(serializers.ModelSerializer):
    user_username = serializers.ReadOnlyField(source='user__username')
    challenge_name = serializers.ReadOnlyField(source='challenge__name')
    
    class Meta:
        model = ChallengeProgress
        fields = ['id', 'challenge', 'user', 'user_username', 'challenge_name',
                  'current_value', 'target_value', 'streak_days', 'last_updated',
                  'is_completed', 'percentage_complete']
        read_only_fields = ['id']


class LeaderboardEntrySerializer(serializers.ModelSerializer):
    user_username = serializers.ReadOnlyField(source='user__username')
    challenge_name = serializers.ReadOnlyField(source='challenge__name')
    
    class Meta:
        model = LeaderboardEntry
        fields = ['id', 'challenge', 'challenge_name', 'user', 'user_username',
                  'score', 'rank', 'points_earned', 'created_at']
        read_only_fields = ['id']


class AchievementSerializer(serializers.ModelSerializer):
    claimed_by = serializers.ReadOnlyField(source='user__username')
    
    class Meta:
        model = Achievement
        fields = ['id', 'user', 'claimed_by', 'name', 'description', 'icon',
                  'rarity', 'category', 'criteria', 'claimed_at']
        read_only_fields = ['id']


class AchievementRecordSerializer(serializers.ModelSerializer):
    user_username = serializers.ReadOnlyField(source='user__username')
    
    class Meta:
        model = AchievementRecord
        fields = ['id', 'user', 'user_username', 'type', 'name', 'details',
                  'points', 'claimed_at']
        read_only_fields = ['id']


class ChallengeProgressCreateSerializer(serializers.Serializer):
    """Serializer for creating/updating challenge progress."""
    challenge = serializers.CharField()
    value = serializers.DecimalField(max_digits=10, decimal_places=2)
    completed = serializers.BooleanField(default=False)


class LeaderboardQuerySerializer(serializers.Serializer):
    """Serializer for leaderboard queries."""
    challenge = serializers.CharField()
    limit = serializers.IntegerField(default=10)


class AchievementClaimSerializer(serializers.Serializer):
    """Serializer for claiming achievements."""
    achievement = serializers.CharField()
    criteria = serializers.JSONField(required=False, default=dict)
