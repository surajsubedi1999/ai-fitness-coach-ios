from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from .models import MealPlan, MealRecipe, DailyLog, MacroBurn, UserPreferences
from .services.ollama import call_ollama_nutrition_targets, call_ollama_recipe_recommendations


class MealPlanViewSet(viewsets.ModelViewSet):
    """
    Meal Planning API
    
    Generate and manage weekly meal plans based on goals and preferences.
    """
    queryset = MealPlan.objects.all()
    serializer_class = 'fitness.serializers.MealPlanSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['day_of_week']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        """Create meal plan with AI recommendations."""
        user = self.request.user
        day = serializer.validated_data.get('day_of_week', 'Monday')
        
        # Generate personalized nutrition targets using Ollama
        preferences = UserPreferences.objects.filter(user=user).first()
        if preferences:
            try:
                targets = call_ollama_nutrition_targets(
                    username=user.username,
                    goal=preferences.goal,
                    height_inches=preferences.height_inches,
                    weight_kg=preferences.weight_kg,
                    age=preferences.age,
                    gender=preferences.gender,
                    workout_burn=0,
                    last_week_weights=[],
                    preferences=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                    disliked_foods=str(preferences.disliked_foods) if preferences.disliked_foods else None
                )
                
                MealPlan.objects.create(
                    user=user,
                    day_of_week=day,
                    target_calories=targets.get('target_calories', 2000),
                    protein_grams=targets.get('protein_grams', 150),
                    carbs_grams=targets.get('carbs_grams', 200),
                    fat_grams=targets.get('fat_grams', 65),
                    meal_slots=targets.get('meal_slots', ['breakfast', 'lunch', 'dinner', 'snack']),
                    created_at=self.request.created_at or self._get_today()
                )
            except:
                pass
    
    @action(detail=False, methods=['post'])
    def generate(self, request):
        """Generate meal plan for user."""
        preferences = UserPreferences.objects.filter(user=request.user).first()
        
        if not preferences:
            return Response({
                'error': 'Please set up your preferences first'
            }, status=status.HTTP_400_BAD_REQUEST)
        
        try:
            targets = call_ollama_nutrition_targets(
                username=request.user.username,
                goal=preferences.goal,
                height_inches=preferences.height_inches,
                weight_kg=preferences.weight_kg,
                age=preferences.age,
                gender=preferences.gender,
                workout_burn=0,
                last_week_weights=[],
                preferences=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                disliked_foods=str(preferences.disliked_foods) if preferences.disliked_foods else None
            )
            
            for day in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']:
                MealPlan.objects.get_or_create(
                    user=request.user,
                    day_of_week=day,
                    defaults={
                        'target_calories': targets.get('target_calories', 2000),
                        'protein_grams': targets.get('protein_grams', 150),
                        'carbs_grams': targets.get('carbs_grams', 200),
                        'fat_grams': targets.get('fat_grams', 65),
                        'meal_slots': targets.get('meal_slots', ['breakfast', 'lunch', 'dinner', 'snack']),
                        'is_processed': True
                    }
                )
            
            return Response({
                'message': 'Meal plan generated successfully',
                'plan': targets
            })
            
        except Exception as e:
            return Response({
                'error': str(e)
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

    @action(detail=True, methods=['get'])
    def recipes(self, request, pk=None):
        """Get recipe suggestions for this meal plan."""
        meal = self.get_object()
        
        # Get recipe recommendations using Ollama
        preferences = UserPreferences.objects.filter(user=request.user).first()
        
        recipes = []
        if preferences:
            recipe_suggestions = call_ollama_recipe_recommendations(
                goal=preferences.goal,
                available_ingredients=[],
                budget_per_meal=preferences.budget_per_meal,
                restrictions=str(preferences.dietary_restrictions) if preferences.dietary_restrictions else None,
                preferred_cuisines=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                disliked_ingredients=str(preferences.disliked_foods) if preferences.disliked_foods else None
            )
            
            recipes = recipe_suggestions
        
        return Response({
            'recipes': recipes,
            'target_calories': meal.target_calories
        })


class DailyLogViewSet(viewsets.ModelViewSet):
    """
    Daily Meal Logging API
    
    Log meals and track daily nutrition intake.
    """
    queryset = DailyLog.objects.all()
    serializer_class = 'fitness.serializers.DailyLogSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['date']
    ordering_fields = ['-date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        """Log today's meals."""
        user = self.request.user
        today = self._get_today()
        
        DailyLog.objects.get_or_create(
            user=user,
            date=today,
            defaults=serializer.validated_data
        )

    @action(detail=True, methods=['post'])
    def add_meal(self, request, pk=None):
        """Add a meal to today's log."""
        log = self.get_object()
        
        meal_data = {
            'name': request.data.get('name', 'Added Meal'),
            'type': request.data.get('type', 'OTHER'),
            'calories': request.data.get('calories', 0),
            'protein': request.data.get('protein', 0),
            'carbs': request.data.get('carbs', 0),
            'fat': request.data.get('fat', 0)
        }
        
        log.meals.append(meal_data)
        log.total_calories += meal_data['calories']
        log.total_protein += meal_data['protein']
        log.total_carbs += meal_data['carbs']
        log.total_fat += meal_data['fat']
        log.save()
        
        return Response({
            'message': 'Meal added successfully',
            'log': log
        })

    @action(detail=True, methods=['delete'])
    def remove_meal(self, request, pk=None):
        """Remove a meal from log."""
        log = self.get_object()
        
        meal_id = request.data.get('meal_id')
        log.meals = [m for m in log.meals if m.get('id') != meal_id]
        log.save()
        
        return Response({
            'message': 'Meal removed successfully',
            'log': log
        })


class MacroBurnViewSet(viewsets.ModelViewSet):
    """
    Macro Burn API
    
    Track macros burned from workouts.
    """
    queryset = MacroBurn.objects.all()
    serializer_class = 'fitness.serializers.MacroBurnSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['date']
    ordering_fields = ['-date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=True, methods=['get'])
    def daily_budget(self, request, pk=None):
        """Get today's calorie budget and progress."""
        log = self.get_object()
        preferences = UserPreferences.objects.filter(user=request.user).first()
        
        if not preferences:
            return Response({
                'error': 'Please set up preferences first'
            }, status=status.HTTP_400_BAD_REQUEST)
        
        today = self._get_today()
        today_log = DailyLog.objects.filter(user=request.user, date=today).first()
        
        target_calories = preferences.target_calories if hasattr(preferences, 'target_calories') else 2000
        burned_calories = sum(mb.calories_burned for mb in MacroBurn.objects.filter(
            user=request.user,
            date__day=today.day
        ))
        
        remaining = target_calories - burned_calories
        
        return Response({
            'date': today.strftime('%Y-%m-%d'),
            'target_calories': target_calories,
            'burned_calories': burned_calories,
            'remaining_calories': remaining,
            'percentage_burned': float((burned_calories / target_calories) * 100) if target_calories else 0
        })


def _get_today():
    from django.utils import timezone
    return timezone.localdate()
