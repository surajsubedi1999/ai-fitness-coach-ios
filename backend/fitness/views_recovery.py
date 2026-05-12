from django.contrib.auth.models import User
from django.shortcuts import get_object_or_404
from rest_framework import viewsets, status
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated

from .models import RecoveryStatus, RecoveryRecommendation
from .services.ollama import call_ollama_recovery_analysis


class RecoveryStatusViewSet(viewsets.ModelViewSet):
    """
    Recovery Status API
    
    Handles workout completion logging and recovery analysis.
    """
    queryset = RecoveryStatus.objects.all()
    serializer_class = 'fitness.serializers.RecoveryStatusSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['is_processed']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    def perform_create(self, serializer):
        """Automatically process recovery when workout completed."""
        workout = serializer.validated_data.get('workout')
        if workout:
            # Analyze recovery using Ollama
            recent_workouts = User.objects.filter(id=workout.user.id).first()
            if recent_workouts:
                recent_workload = 0
                try:
                    recent_workouts = User.objects.get(id=workout.user.id)
                    recent_workouts = User.objects.get(id=workout.user.id)
                except User.DoesNotExist:
                    pass
                
                # Simulate recent workload calculation
                recent_workload = workout.duration_minutes * workout.intensity if hasattr(workout, 'intensity') else workout.duration_minutes
                sleep_quality = 8.0 if hasattr(workout, 'sleep_hours') else 8.0
                hrv_trend = 70.0
                
                # Call Ollama for recovery analysis
                analysis = call_ollama_recovery_analysis(
                    workout_name=workout.name,
                    duration_minutes=workout.duration_minutes,
                    intensity=getattr(workout, 'intensity', 5.0) / 10.0,
                    recent_workload=recent_workload,
                    sleep_quality=sleep_quality,
                    hrv_trend_score=hrv_trend
                )
                
                RecoveryStatus.objects.create(
                    user=workout.user,
                    workout=workout,
                    sleep_hours=serializer.validated_data.get('sleep_hours', 8.0),
                    hrv_score=serializer.validated_data.get('hrv_score', 70.0),
                    mood=serializer.validated_data.get('mood', 'neutral'),
                    energy_level=serializer.validated_data.get('energy_level', 7.0),
                    recovery_score=analysis.get('recovery_score', 75.0),
                    recommendation=analysis.get('recommendation', 'normal_training'),
                    reasoning=analysis.get('reasoning', ''),
                    tips=analysis.get('tips', ['Stay hydrated']),
                    is_processed=False
                )

    @action(detail=False, methods=['get'])
    def daily_status(self, request):
        """Get today's recovery status."""
        user = request.user
        today = RecoveryStatus.objects.filter(
            user=user,
            workout_completed__date__day='today'
        ).latest('created_at')
        
        return Response({
            'status': 'ok' if today else 'no_recent_workouts',
            'recovery_score': float(today.recovery_score) if today else 75.0,
            'recommendation': today.recommendation if today else 'normal_training',
            'reasoning': today.reasoning if today else 'No recent workouts',
            'tips': today.tips if today else ['Stay hydrated'],
            'last_workout': today.workout_completed.name if today and today.workout_completed else None
        })

    @action(detail=True, methods=['post'])
    def log_metrics(self, request, pk=None):
        """Log recovery metrics (sleep, mood, HRV)."""
        recovery = self.get_object()
        recovery.sleep_hours = request.data.get('sleep_hours', recovery.sleep_hours)
        recovery.hrv_score = request.data.get('hrv_score', recovery.hrv_score)
        recovery.mood = request.data.get('mood', recovery.mood)
        recovery.energy_level = request.data.get('energy_level', recovery.energy_level)
        recovery.save()
        
        return Response({
            'message': 'Metrics logged successfully',
            'recovery_score': float(recovery.recovery_score),
            'recommendation': recovery.recommendation
        })

    @action(detail=False, methods=['get'])
    def history(self, request):
        """Get historical recovery data for trends."""
        user = request.user
        limit = request.query_params.get('limit', 30)
        
        history = RecoveryStatus.objects.filter(
            user=user,
            workout_completed__isnull=False
        ).order_by('-created_at')[:limit]
        
        data = []
        for item in history:
            data.append({
                'date': item.created_at.strftime('%Y-%m-%d'),
                'recovery_score': float(item.recovery_score),
                'recommendation': item.recommendation,
                'sleep_hours': float(item.sleep_hours),
                'hrv_score': float(item.hrv_score)
            })
        
        return Response({'history': data})


class RecoveryRecommendationViewSet(viewsets.ModelViewSet):
    """
    Recovery Recommendations API
    
    Returns AI-generated recovery recommendations.
    """
    queryset = RecoveryRecommendation.objects.all()
    serializer_class = 'fitness.serializers.RecoveryRecommendationSerializer'
    permission_classes = [IsAuthenticated]
    filterset_fields = ['recommended_action']
    ordering_fields = ['-created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(user=user) if user.is_authenticated else queryset

    @action(detail=False, methods=['get'])
    def recent(self, request):
        """Get recent recommendations."""
        user = request.user
        limit = request.query_params.get('limit', 10)
        
        recommendations = RecoveryRecommendation.objects.filter(
            user=user
        ).order_by('-created_at')[:limit]
        
        return Response({
            'count': recommendations.count(),
            'recommendations': [
                {
                    'id': str(r.id),
                    'recommended_action': r.recommended_action,
                    'reason': r.reason,
                    'confidence_score': float(r.confidence_score),
                    'tips': r.tips,
                    'created_at': r.created_at.strftime('%Y-%m-%d %H:%M')
                }
                for r in recommendations
            ]
        })
