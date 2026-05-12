from django.apps import AppConfig


class FitnessConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'fitness'
    verbose_name = 'AI Fitness App'
    
    def ready(self):
        # Import signals if needed
        pass
