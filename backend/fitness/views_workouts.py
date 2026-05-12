from rest_framework import viewsets
from django.contrib.auth.models import User
from .models import WorkoutPlan, ExerciseLibrary, WorkoutSession
from .serializers import WorkoutPlanSerializer, ExerciseLibrarySerializer, WorkoutSessionSerializer
from .services.ollama import call_ollama
from datetime import datetime, timedelta


class WorkoutPlanViewSet(viewsets.ModelViewSet):
    """
    Workout Plans API
    
    Generate and manage personalized workout plans.
    """
    queryset = WorkoutPlan.objects.all()
    serializer_class = WorkoutPlanSerializer
    permission_classes = []
    filterset_fields = ['difficulty', 'equipment_required']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get', 'post'])
    def generate(self, request):
        """Generate personalized workout using Ollama."""
        params = request.data if request.method == 'POST' else {}
        
        user = request.user
        goal = params.get('goal', user.goal)
        fitness_level = params.get('fitness_level', user.fitness_level or 'intermediate')
        equipment = params.get('equipment', 'bodyweight')
        duration = params.get('duration', 45)
        energy = params.get('energy', 'medium')
        
        # Generate workout using Ollama
        prompt = f"""Generate a workout for:
- User goal: {goal}
- Fitness level: {fitness_level}
- Available equipment: {equipment}
- Location: {params.get('location', 'home') or 'home'}
- Time available: {duration} minutes
- Energy level: {energy}
- Focus areas: {params.get('focus', []) or ['strength']}
- Avoid: {params.get('avoid', []) or []}

Generate workout in JSON:
{{
  "name": "<workout name>",
  "difficulty": "<beginner/intermediate/advanced>",
  "duration": <minutes>,
  "exercises": [
    {{
      "exercise": "<exercise name>",
      "sets": <number>,
      "reps_range": "<range or AMRAP>",
      "rest_seconds": <number>,
      "instructions": "<brief>",
      "video_url": "<url or null>"
    }},
    ...
  ],
  "warmup": [...],
  "cooldown": [...]
}}
"""
        
        result = call_ollama(prompt)
        
        if result['error'] is None and result['response']:
            try:
                workout = eval(result['response'])
                WorkoutPlan.objects.create(
                    user=user,
                    name=workout.get('name', 'Generated Workout'),
                    exercises_json=workout.get('exercises', []),
                    difficulty=workout.get('difficulty', 'intermediate'),
                    duration_minutes=workout.get('duration', duration),
                    equipment_required=equipment,
                    warmup_exercises=workout.get('warmup', []),
                    cooldown_exercises=workout.get('cooldown', []),
                    tags=['generated']
                )
                return Response({
                    'message': 'Workout generated successfully',
                    'workout': workout,
                    'plan_id': workout['id'] if 'id' in workout else None
                })
            except:
                pass
        
        # Fallback to templates
        return Response({
            'message': 'Using template workout',
            'fallback': True
        })

    @action(detail=True, methods=['post'])
    def complete(self, request, pk=None):
        """Mark workout plan as completed."""
        plan = self.get_object()
        session = WorkoutSession.objects.create(
            user=plan.user,
            workout_plan=plan,
            exercises_completed=request.data.get('exercises', []),
            actual_sets=request.data.get('sets', []),
            actual_reps=request.data.get('reps', []),
            notes=request.data.get('notes', ''),
            duration_minutes=request.data.get('duration', plan.duration_minutes),
            rating=request.data.get('rating', 5),
            perceived_exhaustion=request.data.get('exhaustion', 5)
        )
        
        return Response({
            'message': 'Workout completed!',
            'session': session
        })


class ExerciseLibraryViewSet(viewsets.ModelViewSet):
    """
    Exercise Library API
    
    Browse and search exercise library.
    """
    queryset = ExerciseLibrary.objects.all()
    serializer_class = ExerciseLibrarySerializer
    permission_classes = []
    filterset_fields = ['category', 'difficulty']
    search_fields = ['name', 'muscles_targeted']

    @action(detail=True, methods=['get'])
    def progressions(self, request, pk=None):
        """Get exercise progressions (harder variations)."""
        exercise = self.get_object()
        return Response({
            'progressions': exercise.progressions
        })

    @action(detail=True, methods=['get'])
    def regressions(self, request, pk=None):
        """Get exercise regressions (easier variations)."""
        exercise = self.get_object()
        return Response({
            'regressions': exercise.regressions
        })


class WorkoutSessionViewSet(viewsets.ModelViewSet):
    """
    Workout Sessions API
    
    Track completed workout sessions.
    """
    queryset = WorkoutSession.objects.all()
    serializer_class = WorkoutSessionSerializer
    permission_classes = []
    filterset_fields = ['date_completed', 'workout_plan']
    ordering_fields = ['-date_completed']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get'])
    def history(self, request):
        """Get workout history."""
        user = request.user
        limit = request.query_params.get('limit', 20)
        
        history = WorkoutSession.objects.filter(
            user=user
        ).order_by('-date_completed')[:limit]
        
        return Response({
            'sessions': [
                {
                    'id': str(s.id),
                    'name': s.workout_plan.name if s.workout_plan else 'Custom Workout',
                    'date_completed': s.date_completed.strftime('%Y-%m-%d'),
                    'duration_minutes': s.duration_minutes,
                    'rating': s.rating,
                    'completion_rate': float(s.completion_rate)
                }
                for s in history
            ]
        })

    @action(detail=False, methods=['get'])
    def stats(self, request):
        """Get workout statistics."""
        user = request.user
        
        workouts = WorkoutSession.objects.filter(
            user=user
        )
        
        total_workouts = workouts.count()
        total_duration = sum(s.duration_minutes for s in workouts)
        avg_rating = float(workouts.aggregate(avg=Avg('rating'))['avg']) if total_workouts else 0
        completion_rates = workouts.values('workout_plan').annotate(
            avg_completion=Avg('completion_rate')
        )
        
        return Response({
            'total_workouts': total_workouts,
            'total_duration_minutes': total_duration,
            'average_rating': round(avg_rating, 2),
            'completion_rates': list(completion_rates)
        })
