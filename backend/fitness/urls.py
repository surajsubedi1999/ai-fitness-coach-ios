from django.urls import include, path
from rest_framework.routers import DefaultRouter
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from .views import (
    WorkoutViewSet,
    ExerciseViewSet,
    MealViewSet,
    FitnessGoalViewSet,
    DailyActivityViewSet,
)
from .views_recovery import RecoveryStatusViewSet, RecoveryRecommendationViewSet
from .views_nutrition import MealPlanViewSet, DailyLogViewSet, MacroBurnViewSet
from .views_insights import InsightViewSet, GoalViewSet, WorkoutEffectivenessViewSet
from .views_workouts import WorkoutPlanViewSet, ExerciseLibraryViewSet, WorkoutSessionViewSet
from .views_social import (
    FriendViewSet,
    ChallengeViewSet,
    ChallengeProgressViewSet,
    LeaderboardViewSet,
    AchievementViewSet,
    AchievementRecordViewSet,
)
from .views_gamification import (
    StreakViewSet,
    BadgeViewSet,
    BadgeUserViewSet,
    AchievementRecordViewSet as GamificationAchievementRecordViewSet,
)
from .views_auth import LoginView, LogoutView, MeView, RegisterView
from .views_coach import CoachChatView, SyncStatusView

app_name = 'fitness'

router = DefaultRouter()

# Core FitnessDaily SwiftData sync endpoints.
router.register(r'workouts', WorkoutViewSet, basename='workout')
# Register the nested-looking exercise library before the core exercises route,
# otherwise DRF treats /exercises/library/ as an Exercise detail lookup.
router.register(r'exercises/library', ExerciseLibraryViewSet, basename='exercise-library')
router.register(r'exercises', ExerciseViewSet, basename='exercise')
router.register(r'meals', MealViewSet, basename='meal')
router.register(r'goals', FitnessGoalViewSet, basename='fitnessgoal')
router.register(r'daily-activities', DailyActivityViewSet, basename='dailyactivity')

# Phase 1 AI coaching endpoints.
router.register(r'recovery', RecoveryStatusViewSet, basename='recovery')
router.register(r'recommendations', RecoveryRecommendationViewSet, basename='recoveryrecommendation')
router.register(r'meal-plans', MealPlanViewSet, basename='mealplan')
router.register(r'daily-log', DailyLogViewSet, basename='dailylog')
router.register(r'macros/burned', MacroBurnViewSet, basename='macroburn')
router.register(r'insights', InsightViewSet, basename='insight')
router.register(r'insight-goals', GoalViewSet, basename='insightgoal')
router.register(r'workout-effectiveness', WorkoutEffectivenessViewSet, basename='workouteffectiveness')

# Phase 2 advanced workout, social, and gamification endpoints.
router.register(r'workout-plans', WorkoutPlanViewSet, basename='workoutplan')
router.register(r'workout-sessions', WorkoutSessionViewSet, basename='workoutsession')
router.register(r'friends', FriendViewSet, basename='friend')
router.register(r'challenges', ChallengeViewSet, basename='challenge')
router.register(r'challenge-progress', ChallengeProgressViewSet, basename='challengeprogress')
router.register(r'leaderboard', LeaderboardViewSet, basename='leaderboard')
router.register(r'achievements', AchievementViewSet, basename='achievement')
router.register(r'achievement-records', AchievementRecordViewSet, basename='achievementrecord')
router.register(r'streaks', StreakViewSet, basename='streak')
router.register(r'badges', BadgeViewSet, basename='badge')
router.register(r'badges-earned', BadgeUserViewSet, basename='badgeuser')
router.register(r'gamification-records', GamificationAchievementRecordViewSet, basename='gamificationrecord')


class HealthView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request):
        return Response({'status': 'healthy', 'app': 'ai-fitness-coach'})


urlpatterns = [
    path('health/', HealthView.as_view(), name='health'),
    path('auth/register/', RegisterView.as_view(), name='auth-register'),
    path('auth/login/', LoginView.as_view(), name='auth-login'),
    path('auth/me/', MeView.as_view(), name='auth-me'),
    path('auth/logout/', LogoutView.as_view(), name='auth-logout'),
    path('sync/status/', SyncStatusView.as_view(), name='sync-status'),
    path('coach/chat/', CoachChatView.as_view(), name='coach-chat'),
    path('', include(router.urls)),
]
