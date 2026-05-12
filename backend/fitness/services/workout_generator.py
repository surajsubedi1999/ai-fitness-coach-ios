import json
from django.conf import settings
from .ollama import call_ollama

# Workout template system
WORKOUT_TEMPLATES = {
    "upper_body_strength": {
        "name": "Upper Body Strength",
        "exercises": [
            {"exercise": "Push-ups", "sets": 3, "reps": "8-12", "rest": 90},
            {"exercise": "Pull-ups", "sets": 3, "reps": "AMRAP", "rest": 120},
            {"exercise": "Dips", "sets": 3, "reps": "8-10", "rest": 90},
            {"exercise": "Shoulder Press", "sets": 3, "reps": "10-12", "rest": 90}
        ],
        "difficulty": "intermediate",
        "duration": 45
    },
    "lower_body_hypertrophy": {
        "name": "Lower Body Growth",
        "exercises": [
            {"exercise": "Squats", "sets": 4, "reps": "8-10", "rest": 90},
            {"exercise": "Lunges", "sets": 3, "reps": "12 each leg", "rest": 60},
            {"exercise": "Deadlifts", "sets": 3, "reps": "6-8", "rest": 120},
            {"exercise": "Calf Raises", "sets": 4, "reps": "15-20", "rest": 45}
        ],
        "difficulty": "intermediate",
        "duration": 50
    },
    "full_body_maintenance": {
        "name": "Full Body Maintenance",
        "exercises": [
            {"exercise": "Bodyweight Squats", "sets": 3, "reps": "15", "rest": 60},
            {"exercise": "Push-ups", "sets": 3, "reps": "10", "rest": 60},
            {"exercise": "Plank", "sets": 3, "reps": "30s", "rest": 45},
            {"exercise": "Jumping Jacks", "sets": 3, "reps": "45", "rest": 30}
        ],
        "difficulty": "beginner",
        "duration": 30
    },
    "cardio_hiit": {
        "name": "HIIT Cardio Blast",
        "exercises": [
            {"exercise": "Burpees", "sets": 4, "reps": "10", "rest": 30},
            {"exercise": "Mountain Climbers", "sets": 4, "reps": "30s", "rest": 30},
            {"exercise": "High Knees", "sets": 4, "reps": "30s", "rest": 30},
            {"exercise": "Jump Squats", "sets": 4, "reps": "12", "rest": 30}
        ],
        "difficulty": "intermediate",
        "duration": 25
    },
    "mobility_yoga": {
        "name": "Mobility & Yoga Flow",
        "exercises": [
            {"exercise": "Cat-Cow", "sets": 2, "reps": "10", "rest": 15},
            {"exercise": "Downward Dog", "sets": 2, "reps": "30s", "rest": 15},
            {"exercise": "Child's Pose", "sets": 2, "reps": "30s", "rest": 15},
            {"exercise": "Warrior Pose", "sets": 2, "reps": "30s each", "rest": 15}
        ],
        "difficulty": "beginner",
        "duration": 35
    }
}


def generate_workout_with_ollama(user, params):
    """Generate personalized workout using Ollama."""
    prompt = f"""Generate a workout for:
- User goal: {params.get('goal', 'strength')}
- Fitness level: {params.get('fitness_level', 'intermediate')}
- Available equipment: {params.get('equipment', 'bodyweight')}
- Location: {params.get('location', 'home') or 'home'}
- Time available: {params.get('duration', 45)} minutes
- Energy level: {params.get('energy', 'medium')}
- Injury concerns: {params.get('injuries', []) or []}
- Skip exercises for: {params.get('avoid', []) or []}
- Focus areas: {params.get('focus', []) or ['strength']}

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
            workout = json.loads(result['response'])
            return workout
        except:
            pass
    
    return None


def get_template_workout(params):
    """Get workout from templates based on user profile."""
    goal = params.get('goal', 'maintenance')
    equipment = params.get('equipment', 'bodyweight')
    
    template_key = f"{goal}_{equipment}"
    template = WORKOUT_TEMPLATES.get(template_key, WORKOUT_TEMPLATES["full_body_maintenance"])
    
    return {
        "name": template["name"],
        "exercises": template["exercises"],
        "difficulty": template["difficulty"],
        "duration": template["duration"],
        "equipment_required": equipment,
        "warmup": [
            {"exercise": "Arm Circles", "sets": 2, "reps": "30s each", "rest": 15},
            {"exercise": "Torso Twists", "sets": 2, "reps": "20", "rest": 15},
            {"exercise": "Leg Swings", "sets": 2, "reps": "15 each", "rest": 15}
        ],
        "cooldown": [
            {"exercise": "Hamstring Stretch", "sets": 2, "reps": "30s each", "rest": 0},
            {"exercise": "Quad Stretch", "sets": 2, "reps": "30s each", "rest": 0},
            {"exercise": "Child's Pose", "sets": 2, "reps": "30s", "rest": 0}
        ]
    }


def generate_workout(user, params):
    """Main workout generation function with fallback."""
    # Try Ollama first
    ollama_workout = generate_workout_with_ollama(user, params)
    
    if ollama_workout:
        return ollama_workout
    
    # Fallback to templates
    return get_template_workout(params)


def create_workout_plan(workout_data, user):
    """Create workout plan from generated data."""
    from .models import WorkoutPlan
    
    plan = WorkoutPlan.objects.create(
        user=user,
        name=workout_data.get('name', 'Generated Workout'),
        exercises_json=workout_data.get('exercises', []),
        difficulty=workout_data.get('difficulty', 'intermediate'),
        duration_minutes=workout_data.get('duration', 45),
        equipment_required=workout_data.get('equipment_required', 'bodyweight'),
        warmup_exercises=workout_data.get('warmup', []),
        cooldown_exercises=workout_data.get('cooldown', []),
        tags=['generated']
    )
    
    return plan
