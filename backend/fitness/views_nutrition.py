from django.utils import timezone
from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import MealPlan, DailyLog, MacroBurn, UserPreferences
from .serializers import MealPlanSerializer, DailyLogSerializer, MacroBurnSerializer
from .services.ollama import call_ollama_nutrition_targets, call_ollama_recipe_recommendations


def request_user_or_none(request):
    user = getattr(request, 'user', None)
    return user if getattr(user, 'is_authenticated', False) else None


def today():
    return timezone.localdate()


def default_targets():
    return {
        'target_calories': 2000,
        'protein_grams': 150,
        'carbs_grams': 200,
        'fat_grams': 65,
        'meal_slots': ['breakfast', 'lunch', 'dinner', 'snack'],
        'reasoning': 'Default nutrition targets until preferences are configured.',
    }


class MealPlanViewSet(viewsets.ModelViewSet):
    """Generate and manage weekly meal plans."""
    queryset = MealPlan.objects.all()
    serializer_class = MealPlanSerializer
    filterset_fields = ['day_of_week']
    ordering_fields = ['created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=False, methods=['post'])
    def generate(self, request):
        user = request_user_or_none(request)
        preferences = UserPreferences.objects.filter(user=user).first() if user else None
        targets = default_targets()

        if preferences:
            targets = call_ollama_nutrition_targets(
                username=user.username,
                goal=preferences.goal,
                height_inches=preferences.height_inches,
                weight_kg=preferences.weight_kg,
                age=preferences.age,
                gender=preferences.gender,
                workout_burn=request.data.get('workout_burn', 0),
                last_week_weights=[],
                preferences=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                disliked_foods=str(preferences.disliked_foods) if preferences.disliked_foods else None,
            )
            if not targets:
                return Response({'detail': 'Nutrition targets unavailable. No plan was saved.'}, status=503)

        plans = []
        for day_name in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']:
            plan, _ = MealPlan.objects.get_or_create(
                user=user,
                day_of_week=day_name,
                defaults={
                    'target_calories': targets.get('target_calories', 2000),
                    'protein_grams': targets.get('protein_grams', 150),
                    'carbs_grams': targets.get('carbs_grams', 200),
                    'fat_grams': targets.get('fat_grams', 65),
                    'meal_slots': targets.get('meal_slots', ['breakfast', 'lunch', 'dinner', 'snack']),
                },
            )
            plans.append(plan)

        return Response({
            'message': 'Meal plan generated successfully',
            'targets': targets,
            'plans': MealPlanSerializer(plans, many=True).data,
        })

    @action(detail=True, methods=['get'])
    def recipes(self, request, pk=None):
        meal_plan = self.get_object()
        user = request_user_or_none(request)
        preferences = UserPreferences.objects.filter(user=user).first() if user else None
        recipes = []
        if preferences:
            recipes = call_ollama_recipe_recommendations(
                goal=preferences.goal,
                available_ingredients=[],
                budget_per_meal=preferences.budget_per_meal,
                restrictions=str(preferences.dietary_restrictions) if preferences.dietary_restrictions else None,
                preferred_cuisines=str(preferences.preferred_cuisines) if preferences.preferred_cuisines else None,
                disliked_ingredients=str(preferences.disliked_foods) if preferences.disliked_foods else None,
            )
        return Response({'recipes': recipes, 'target_calories': meal_plan.target_calories})


class DailyLogViewSet(viewsets.ModelViewSet):
    """Log meals and track daily nutrition intake."""
    queryset = DailyLog.objects.all()
    serializer_class = DailyLogSerializer
    filterset_fields = ['date']
    ordering_fields = ['date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=True, methods=['post'])
    def add_meal(self, request, pk=None):
        log = self.get_object()
        meal_data = {
            'name': request.data.get('name', 'Added Meal'),
            'type': request.data.get('type', 'Other'),
            'calories': int(request.data.get('calories', 0)),
            'protein': float(request.data.get('protein', 0)),
            'carbs': float(request.data.get('carbs', 0)),
            'fat': float(request.data.get('fat', 0)),
        }
        log.meals.append(meal_data)
        log.total_calories += meal_data['calories']
        log.total_protein += meal_data['protein']
        log.total_carbs += meal_data['carbs']
        log.total_fat += meal_data['fat']
        log.save()
        return Response({'message': 'Meal added successfully', 'log': DailyLogSerializer(log).data})

    @action(detail=True, methods=['delete'])
    def remove_meal(self, request, pk=None):
        log = self.get_object()
        meal_id = request.data.get('meal_id')
        log.meals = [m for m in log.meals if m.get('id') != meal_id]
        log.save()
        return Response({'message': 'Meal removed successfully', 'log': DailyLogSerializer(log).data})


class MacroBurnViewSet(viewsets.ModelViewSet):
    """Track macros burned from workouts."""
    queryset = MacroBurn.objects.all()
    serializer_class = MacroBurnSerializer
    filterset_fields = ['date']
    ordering_fields = ['date']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=False, methods=['get'])
    def daily_budget(self, request):
        user = request_user_or_none(request)
        preferences = UserPreferences.objects.filter(user=user).first() if user else None
        target_calories = getattr(preferences, 'target_calories', 2000) if preferences else 2000
        burned_calories = sum(mb.calories_burned for mb in MacroBurn.objects.filter(user=user, date__date=today()))
        remaining = target_calories - burned_calories
        return Response({
            'date': today().strftime('%Y-%m-%d'),
            'target_calories': target_calories,
            'burned_calories': burned_calories,
            'remaining_calories': remaining,
            'percentage_burned': float((burned_calories / target_calories) * 100) if target_calories else 0,
        })
