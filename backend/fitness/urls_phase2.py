from django.urls import path, include
from rest_framework.routers import DefaultRouter
from rest_framework.viewsets import ViewSet

from .views import (
    WorkoutViewSet, ExerciseViewSet, MealViewSet, FitnessGoalViewSet,
    DailyActivityViewSet
)
from .views_workouts import WorkoutPlanViewSet, ExerciseLibraryViewSet, WorkoutSessionViewSet
from .views_social import FriendViewSet, ChallengeViewSet, ChallengeProgressViewSet, \
    LeaderboardViewSet, AchievementViewSet, AchievementRecordViewSet
from .views_gamification import StreakViewSet, BadgeViewSet, BadgeUserViewSet, AchievementRecordViewSet as AchievementRecordViewSet
from .services.workout_generator import generate_workout

app_name = 'fitness'

# Workout generation API
router = DefaultRouter()

# Core workout endpoints
router.register(r'workouts', WorkoutViewSet, basename='workout')
router.register(r'exercises', ExerciseViewSet, basename='exercise')
router.register(r'meals', MealViewSet, basename='meal')
router.register(r'goals', FitnessGoalViewSet, basename='fitnessgoal')
router.register(r'daily-activity', DailyActivityViewSet, basename='dailyactivity')

# Phase 2 - Advanced workout features
router.register(r'workout-plans', WorkoutPlanViewSet, basename='workoutplan')
router.register(r'exercises/library', ExerciseLibraryViewSet, basename='exercise_library')
router.register(r'workout-sessions', WorkoutSessionViewSet, basename='workout_session')

# Social features
router.register(r'friends', FriendViewSet, basename='friend')
router.register(r'challenges', ChallengeViewSet, basename='challenge')
router.register(r'challenge-progress', ChallengeProgressViewSet, basename='challenge_progress')
router.register(r'leaderboard', LeaderboardViewSet, basename='leaderboard')
router.register(r'achievements', AchievementViewSet, basename='achievement')
router.register(r'achievements/records', AchievementRecordViewSet, basename='achievement_record')

# Gamification
router.register(r'streaks', StreakViewSet, basename='streak')
router.register(r'badges', BadgeViewSet, basename='badge')
router.register(r'badges-earned', BadgeUserViewSet, basename='badge_user')

# Workout generation
@router.register(r'workouts/generate', WorkoutPlanViewSet, basename='workout_generate')
class WorkoutGenerateView:
    def get(self, request, *args, **kwargs):
        params = request.query_params if hasattr(request, 'query_params') else {}
        workout_data = generate_workout(request.user, params)
        
        return Response({
            'workout': workout_data,
            'message': 'Workout generated'
        })

urlpatterns = [
    path('', include(router.urls)),
    path('api/', include(router.urls)),
]
