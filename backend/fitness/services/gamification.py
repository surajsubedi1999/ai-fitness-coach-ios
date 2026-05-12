import json
from decimal import Decimal
from django.db.models import Sum, Avg
from django.utils import timezone
from datetime import timedelta, date
from .ollama import call_ollama


class GamificationEngine:
    def __init__(self):
        self.badge_definitions = {}
        self.achievement_definitions = {}
    
    def initialize(self):
        """Initialize with default badges and achievements."""
        self.badge_definitions = {
            "first_workout": {
                "name": "First Steps",
                "description": "Complete your first workout",
                "icon": "🎯",
                "rarity": "common",
                "category": "fitness",
                "criteria": {"type": "workout_completion"},
                "requirements": 1,
                "points_value": 50
            },
            "seven_day_streak": {
                "name": "Week Warrior",
                "description": "Maintain a 7-day workout streak",
                "icon": "🔥",
                "rarity": "uncommon",
                "category": "streak",
                "criteria": {"type": "streak_days", "days": 7},
                "requirements": 7,
                "points_value": 200
            },
            "thirty_day_streak": {
                "name": "Iron Will",
                "description": "Maintain a 30-day workout streak",
                "icon": "💪",
                "rarity": "rare",
                "category": "streak",
                "criteria": {"type": "streak_days", "days": 30},
                "requirements": 30,
                "points_value": 500
            },
            "challenge_winner": {
                "name": "Challenge Champion",
                "description": "Win a social challenge",
                "icon": "🏆",
                "rarity": "epic",
                "category": "social",
                "criteria": {"type": "challenge_completed"},
                "requirements": 1,
                "points_value": 300
            },
            "perfect_form": {
                "name": "Perfect Form",
                "description": "Complete 10 workouts with 90%+ form score",
                "icon": "⭐",
                "rarity": "legendary",
                "category": "quality",
                "criteria": {"type": "perfect_form_count", "count": 10},
                "requirements": 10,
                "points_value": 400
            }
        }
        
        self.achievement_definitions = {
            "total_workouts": {
                "name": "Workout Junkie",
                "description": "Complete 50 total workouts",
                "icon": "📊",
                "rarity": "common",
                "points": 250
            },
            "total_hours": {
                "name": "Time Commitment",
                "description": "Log 100 total workout hours",
                "icon": "⏱️",
                "rarity": "uncommon",
                "points": 300
            },
            "challenge_participation": {
                "name": "Team Player",
                "description": "Join 10 challenges",
                "icon": "👥",
                "rarity": "rare",
                "points": 350
            }
        }
    
    def update_streaks(self, user):
        """Update user streaks for today."""
        today = date.today()
        yesterday = today - timedelta(days=1)
        
        # Check if user worked out today
        today_workouts = user.workout_sessions.filter(
            date_completed__day=today
        ).exists()
        
        if today_workouts:
            # Get or create active streak
            streak = user.streaks.filter(
                activity_type='workouts',
                is_active=True
            ).first()
            
            if streak:
                streak.consecutive_days += 1
                streak.last_activity = timezone.now()
                streak.save()
                return streak
            
            # Create new streak
            from .models import Streak
            streak = Streak.objects.create(
                user=user,
                activity_type='workouts',
                started_at=timezone.now(),
                consecutive_days=1,
                last_activity=timezone.now()
            )
            return streak
        else:
            # Reset streak
            user.streaks.filter(
                activity_type='workouts',
                is_active=True
            ).update(ended_at=timezone.now())
            
            return None
    
    def check_badge_criteria(self, user, badge_name):
        """Check if user qualifies for a badge."""
        if badge_name not in self.badge_definitions:
            return False
        
        badge = self.badge_definitions[badge_name]
        criteria = badge['criteria']
        
        # Check criteria
        if criteria['type'] == 'streak_days':
            required_days = criteria.get('days', 7)
            active_streak = user.streaks.filter(
                activity_type='workouts',
                is_active=True
            ).first()
            
            if active_streak and active_streak.consecutive_days >= required_days:
                return True
        
        elif criteria['type'] == 'workout_completion':
            total_workouts = user.workout_sessions.count()
            if total_workouts >= criteria.get('count', 1):
                return True
        
        elif criteria['type'] == 'challenge_completed':
            completed_challenges = user.challenge_progress.filter(
                is_completed=True
            ).count()
            if completed_challenges >= criteria.get('count', 1):
                return True
        
        return False
    
    def earn_badge(self, user, badge_name):
        """Earn a badge for user."""
        badge = self.badge_definitions[badge_name]
        
        # Check criteria
        if not self.check_badge_criteria(user, badge_name):
            return False
        
        # Check if already earned
        from .models import BadgeUser, Badge
        badge = Badge.objects.get(name=badge_name)
        
        existing = BadgeUser.objects.filter(
            user=user,
            badge=badge
        ).first()
        
        if existing:
            return existing
        
        # Create badge ownership
        BadgeUser.objects.create(
            user=user,
            badge=badge,
            earned_at=timezone.now()
        )
        
        return True
    
    def get_user_badges(self, user):
        """Get all badges for user."""
        from .models import BadgeUser
        badges = BadgeUser.objects.filter(user=user)
        
        return [
            {
                'id': str(b.id),
                'badge': b.badge.name,
                'description': b.badge.description,
                'icon': b.badge.icon,
                'rarity': b.badge.rarity,
                'earned_at': b.earned_at.strftime('%Y-%m-%d %H:%M')
            }
            for b in badges
        ]
    
    def get_active_streaks(self, user):
        """Get active streaks for user."""
        from .models import Streak
        streaks = Streak.objects.filter(
            user=user,
            is_active=True
        )
        
        return [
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
