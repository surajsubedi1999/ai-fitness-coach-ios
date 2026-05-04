from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import DailyActivityViewSet, ExerciseViewSet, FitnessGoalViewSet, MealViewSet, WorkoutViewSet

router = DefaultRouter()
router.register(r"workouts", WorkoutViewSet)
router.register(r"exercises", ExerciseViewSet)
router.register(r"meals", MealViewSet)
router.register(r"goals", FitnessGoalViewSet)
router.register(r"daily-activities", DailyActivityViewSet)

urlpatterns = [
    path("", include(router.urls)),
]
