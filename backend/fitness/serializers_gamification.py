from rest_framework import serializers
from .models import Streak, Badge, BadgeUser, AchievementRecord


class StreakSerializer(serializers.ModelSerializer):
    class Meta:
        model = Streak
        fields = ['id', 'user', 'activity_type', 'consecutive_days',
                  'started_at', 'ended_at', 'last_activity', 'is_active']
        read_only_fields = ['id']


class BadgeSerializer(serializers.ModelSerializer):
    class Meta:
        model = Badge
        fields = ['id', 'name', 'description', 'icon', 'rarity',
                  'category', 'criteria', 'requirements', 'points_value',
                  'is_active', 'created_at']
        read_only_fields = ['id']


class BadgeUserSerializer(serializers.ModelSerializer):
    user_username = serializers.ReadOnlyField(source='user__username')
    badge_name = serializers.ReadOnlyField(source='badge__name')
    
    class Meta:
        model = BadgeUser
        fields = ['id', 'user', 'user_username', 'badge', 'badge_name',
                  'earned_at', 'notes']
        read_only_fields = ['id']


class AchievementRecordSerializer(serializers.ModelSerializer):
    class Meta:
        model = AchievementRecord
        fields = ['id', 'user', 'type', 'name', 'details', 'points', 'claimed_at']
        read_only_fields = ['id']


class StreakExtendSerializer(serializers.Serializer):
    """Serializer for extending streaks."""
    type = serializers.CharField(required=False)


class BadgeClaimSerializer(serializers.Serializer):
    """Serializer for claiming badges."""
    criteria = serializers.JSONField(required=False, default=dict)
