import json
from datetime import datetime, timedelta
from decimal import Decimal


class PeriodizationEngine:
    """
    Training periodization engine for building training cycles.
    """
    
    def __init__(self):
        self.phases = {
            'foundation': {
                'duration_weeks': 4,
                'focus': 'technique',
                'volume': 'moderate',
                'intensity': 'low-to-moderate',
                'description': 'Building base strength and technique'
            },
            'hypertrophy': {
                'duration_weeks': 4,
                'focus': 'volume',
                'volume': 'high',
                'intensity': 'moderate',
                'description': 'Maximizing muscle growth'
            },
            'strength': {
                'duration_weeks': 4,
                'focus': 'intensity',
                'volume': 'moderate',
                'intensity': 'high',
                'description': 'Increasing strength'
            },
            'peaking': {
                'duration_weeks': 2,
                'focus': 'peaks',
                'volume': 'low-to-moderate',
                'intensity': 'maximal',
                'description': 'Final strength and power'
            }
        }
        
        self.cycle_templates = {
            'general_strength': {
                'phases': ['foundation', 'hypertrophy', 'strength', 'peaking'],
                'total_weeks': 16
            },
            'hypertrophy': {
                'phases': ['foundation', 'hypertrophy', 'peaking'],
                'total_weeks': 12
            },
            'preparation': {
                'phases': ['foundation', 'strength', 'peaking'],
                'total_weeks': 10
            }
        }
    
    def generate_cycle(self, user, goal, duration_weeks=None):
        """Generate training periodization cycle."""
        if duration_weeks is None:
            duration_weeks = 12
        
        # Select cycle template based on goal
        template_key = f"{goal.lower()}"
        cycle_template = self.cycle_templates.get(template_key, self.cycle_templates['general_strength'])
        
        # Build cycle plan
        cycle = {
            'user': user.username,
            'goal': goal,
            'total_weeks': duration_weeks,
            'start_date': datetime.now(),
            'phases': []
        }
        
        # Build phases
        phase_weeks = min(duration_weeks // len(cycle_template['phases']), 4)
        
        for phase_name in cycle_template['phases']:
            phase_config = self.phases[phase_name]
            phase_weeks = min(phase_config['duration_weeks'], phase_weeks)
            
            # Calculate intensity progression
            week_progression = self.calculate_intensity_progression(
                phase_config['intensity'],
                phase_config['volume']
            )
            
            cycle['phases'].append({
                'name': phase_name,
                'duration_weeks': phase_weeks,
                'focus': phase_config['focus'],
                'description': phase_config['description'],
                'week_range': [
                    cycle['start_date'].date() + timedelta(days=7 * (cycle['phases'].index(self.phase) + 1))
                ]
            })
        
        return cycle
    
    def calculate_intensity_progression(self, target_intensity, target_volume):
        """Calculate weekly intensity progression."""
        # Base intensity scale
        intensity_scale = {
            'low': 0.7,
            'moderate': 0.85,
            'high': 0.95,
            'maximal': 1.0
        }
        
        # Base volume scale
        volume_scale = {
            'low': 0.7,
            'moderate': 1.0,
            'high': 1.3
        }
        
        # Calculate target load (RPE equivalent)
        target_load = intensity_scale.get(target_intensity, 0.85) * volume_scale.get(target_volume, 1.0)
        
        return {
            'target_intensity': target_intensity,
            'target_volume': target_volume,
            'target_load': target_load
        }
    
    def adjust_for_recovery(self, user, last_workout, recovery_score):
        """Adjust training plan based on recovery status."""
        if recovery_score < 60:
            # User needs rest or deload
            return {
                'recommendation': 'rest_day',
                'reason': 'Poor recovery detected',
                'adjustments': {
                    'reduce_volume': True,
                    'reduce_intensity': True,
                    'deload': True
                }
            }
        elif recovery_score < 80:
            # User can train normally
            return {
                'recommendation': 'normal_training',
                'reason': 'Good recovery',
                'adjustments': {}
            }
        else:
            # User can increase intensity
            return {
                'recommendation': 'increase_intensity',
                'reason': 'Excellent recovery',
                'adjustments': {
                    'increase_intensity': True,
                    'add_supersets': True
                }
            }
    
    def progress_tracking(self, user):
        """Track periodization progress."""
        from .models import WorkoutSession
        
        # Get workout history
        workouts = WorkoutSession.objects.filter(
            user=user,
            date_completed__gte=user.workout_sessions.latest('date_completed').date_completed - timedelta(days=30)
        ).order_by('date_completed')
        
        # Calculate progress metrics
        total_workouts = workouts.count()
        total_duration = sum(w.duration_minutes for w in workouts)
        
        # Calculate phase completion
        phases_complete = {
            'foundation': workouts.filter(
                workout_plan__exercises_json__contains=['Push-ups', 'Squats']
            ).count(),
            'hypertrophy': workouts.filter(
                workout_plan__exercises_json__contains=['Squats', 'Deadlifts']
            ).count(),
            'strength': workouts.filter(
                workout_plan__exercises_json__contains=['Heavy Squats', 'Bench Press']
            ).count(),
            'peaking': workouts.filter(
                workout_plan__exercises_json__contains=['Max Weight']
            ).count()
        }
        
        return {
            'total_workouts': total_workouts,
            'total_duration_minutes': total_duration,
            'workouts_last_30_days': total_workouts,
            'avg_workouts_per_week': total_workouts / 4.33,
            'phases_complete': phases_complete
        }
