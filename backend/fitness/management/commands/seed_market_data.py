from django.core.management.base import BaseCommand

from fitness.models import Badge, ExerciseLibrary


EXERCISES = [
    {
        'name': 'Push-up', 'category': 'strength', 'difficulty': 'beginner', 'equipment': 'bodyweight',
        'muscles_targeted': ['chest', 'triceps', 'core'],
        'instructions': 'Start in a high plank, lower under control, press back up while keeping a straight line.',
        'progressions': ['Decline push-up', 'Weighted push-up'], 'regressions': ['Incline push-up', 'Knee push-up'],
        'form_tips': ['Brace core', 'Keep elbows about 45 degrees', 'Do not sag hips'],
        'common_mistakes': ['Flaring elbows', 'Partial range of motion', 'Dropping hips'],
        'equipment_alternatives': ['bench', 'handles'], 'modifications': ['slow eccentric', 'pause reps'], 'tags': ['upper body', 'home'],
    },
    {
        'name': 'Goblet Squat', 'category': 'strength', 'difficulty': 'beginner', 'equipment': 'dumbbell or kettlebell',
        'muscles_targeted': ['quads', 'glutes', 'core'],
        'instructions': 'Hold weight at chest, sit between hips, keep chest tall, stand by driving through mid-foot.',
        'progressions': ['Front squat', 'Tempo goblet squat'], 'regressions': ['Box squat', 'Bodyweight squat'],
        'form_tips': ['Knees track toes', 'Ribs stacked over pelvis'], 'common_mistakes': ['Heels lifting', 'Knees collapsing'],
        'equipment_alternatives': ['backpack', 'medicine ball'], 'modifications': ['box target', 'heels elevated'], 'tags': ['legs', 'strength'],
    },
    {
        'name': 'Romanian Deadlift', 'category': 'strength', 'difficulty': 'intermediate', 'equipment': 'dumbbells',
        'muscles_targeted': ['hamstrings', 'glutes', 'back'],
        'instructions': 'Hinge at hips with soft knees, lower weights close to legs, stand by squeezing glutes.',
        'progressions': ['Single-leg RDL', 'Barbell RDL'], 'regressions': ['Hip hinge drill'],
        'form_tips': ['Neutral spine', 'Feel hamstring stretch'], 'common_mistakes': ['Squatting the hinge', 'Rounding back'],
        'equipment_alternatives': ['kettlebell', 'barbell'], 'modifications': ['reduced range'], 'tags': ['posterior chain'],
    },
    {
        'name': 'Plank', 'category': 'core', 'difficulty': 'beginner', 'equipment': 'bodyweight',
        'muscles_targeted': ['core', 'shoulders'],
        'instructions': 'Hold a straight line from shoulders to ankles while breathing steadily.',
        'progressions': ['Long-lever plank', 'Shoulder tap plank'], 'regressions': ['Knee plank'],
        'form_tips': ['Squeeze glutes', 'Push floor away'], 'common_mistakes': ['Hips too high', 'Low back arch'],
        'equipment_alternatives': [], 'modifications': ['shorter intervals'], 'tags': ['core', 'stability'],
    },
    {
        'name': 'Reverse Lunge', 'category': 'strength', 'difficulty': 'beginner', 'equipment': 'bodyweight',
        'muscles_targeted': ['quads', 'glutes', 'balance'],
        'instructions': 'Step back softly, lower until both knees bend, drive through front foot to stand.',
        'progressions': ['Weighted reverse lunge', 'Deficit reverse lunge'], 'regressions': ['Split squat hold'],
        'form_tips': ['Tall torso', 'Front knee tracks toes'], 'common_mistakes': ['Pushing off back foot', 'Wobbling knee'],
        'equipment_alternatives': ['dumbbells', 'kettlebells'], 'modifications': ['hold support'], 'tags': ['legs', 'unilateral'],
    },
    {
        'name': 'Dumbbell Row', 'category': 'strength', 'difficulty': 'beginner', 'equipment': 'dumbbell',
        'muscles_targeted': ['lats', 'upper back', 'biceps'],
        'instructions': 'Hinge or support on bench, pull elbow toward hip, lower with control.',
        'progressions': ['Renegade row', 'Chest-supported row'], 'regressions': ['Band row'],
        'form_tips': ['Shoulder away from ear', 'Pause at top'], 'common_mistakes': ['Twisting torso', 'Shrugging'],
        'equipment_alternatives': ['band', 'kettlebell'], 'modifications': ['bench support'], 'tags': ['back', 'pull'],
    },
    {
        'name': 'Mountain Climber', 'category': 'conditioning', 'difficulty': 'intermediate', 'equipment': 'bodyweight',
        'muscles_targeted': ['core', 'hip flexors', 'shoulders'],
        'instructions': 'From plank, drive knees toward chest alternating quickly while keeping hips stable.',
        'progressions': ['Cross-body mountain climber'], 'regressions': ['Slow mountain climber'],
        'form_tips': ['Quiet shoulders', 'Fast feet'], 'common_mistakes': ['Bouncing hips', 'Hands too far forward'],
        'equipment_alternatives': [], 'modifications': ['elevated hands'], 'tags': ['hiit', 'cardio'],
    },
    {
        'name': 'Hip Thrust', 'category': 'strength', 'difficulty': 'intermediate', 'equipment': 'bench',
        'muscles_targeted': ['glutes', 'hamstrings'],
        'instructions': 'Upper back on bench, drive hips up, pause and squeeze glutes, lower under control.',
        'progressions': ['Barbell hip thrust', 'Single-leg hip thrust'], 'regressions': ['Glute bridge'],
        'form_tips': ['Chin tucked', 'Ribs down'], 'common_mistakes': ['Overarching low back', 'Feet too far away'],
        'equipment_alternatives': ['couch', 'box'], 'modifications': ['floor bridge'], 'tags': ['glutes'],
    },
    {
        'name': 'Dead Bug', 'category': 'core', 'difficulty': 'beginner', 'equipment': 'bodyweight',
        'muscles_targeted': ['core', 'hip flexors'],
        'instructions': 'Lie on back, press low back down, extend opposite arm and leg slowly, return and switch.',
        'progressions': ['Band dead bug'], 'regressions': ['Heel taps'],
        'form_tips': ['Move slowly', 'Exhale as limbs extend'], 'common_mistakes': ['Low back arching'],
        'equipment_alternatives': ['band'], 'modifications': ['smaller range'], 'tags': ['core', 'control'],
    },
    {
        'name': 'Downward Dog to Cobra Flow', 'category': 'mobility', 'difficulty': 'beginner', 'equipment': 'bodyweight',
        'muscles_targeted': ['shoulders', 'spine', 'hamstrings'],
        'instructions': 'Move from downward dog into cobra with controlled breathing and smooth transitions.',
        'progressions': ['Add push-up transition'], 'regressions': ['Child pose to cobra'],
        'form_tips': ['Breathe through each transition', 'Keep shoulders relaxed'], 'common_mistakes': ['Forcing range', 'Holding breath'],
        'equipment_alternatives': ['yoga mat'], 'modifications': ['knees down'], 'tags': ['mobility', 'recovery'],
    },
]

BADGES = [
    ('First Rep', 'Complete or log your first workout.', 'figure.strengthtraining.traditional', 'common', 'fitness', {'workouts': 1}, 1, 50),
    ('Consistency Spark', 'Train three times in a week.', 'bolt.fill', 'uncommon', 'streak', {'weekly_workouts': 3}, 3, 120),
    ('Protein Pro', 'Hit your protein target for a day.', 'fork.knife.circle.fill', 'common', 'nutrition', {'protein_target_days': 1}, 1, 60),
    ('Recovery Aware', 'Log recovery data after a workout.', 'heart.text.square.fill', 'uncommon', 'recovery', {'recovery_logs': 1}, 1, 100),
    ('Challenge Starter', 'Join your first challenge.', 'person.2.fill', 'common', 'social', {'challenges_joined': 1}, 1, 75),
    ('Ten Workout Club', 'Log ten workouts.', '10.circle.fill', 'rare', 'fitness', {'workouts': 10}, 10, 250),
    ('Mobility Guardian', 'Complete five mobility sessions.', 'figure.flexibility', 'rare', 'mobility', {'mobility_sessions': 5}, 5, 220),
    ('AI Athlete', 'Generate your first AI workout plan.', 'sparkles', 'epic', 'ai', {'ai_plans': 1}, 1, 300),
]


class Command(BaseCommand):
    help = 'Seed market-ready exercise library and badge definitions.'

    def handle(self, *args, **options):
        exercise_count = 0
        for item in EXERCISES:
            _, created = ExerciseLibrary.objects.update_or_create(
                name=item['name'],
                defaults={**item, 'rpe_scale': item.get('rpe_scale', '5-9')},
            )
            exercise_count += int(created)

        badge_count = 0
        for name, description, icon, rarity, category, criteria, requirements, points in BADGES:
            _, created = Badge.objects.update_or_create(
                name=name,
                defaults={
                    'description': description,
                    'icon': icon,
                    'rarity': rarity,
                    'category': category,
                    'criteria': criteria,
                    'requirements': requirements,
                    'points_value': points,
                    'is_active': True,
                },
            )
            badge_count += int(created)

        self.stdout.write(self.style.SUCCESS(
            f'Seeded market data: {exercise_count} new exercises, {badge_count} new badges.'
        ))
