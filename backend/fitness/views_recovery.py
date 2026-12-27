from django.utils import timezone
from rest_framework import viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import RecoveryStatus, RecoveryRecommendation
from .serializers import RecoveryStatusSerializer, RecoveryRecommendationSerializer
from .services.ollama import call_ollama_recovery_analysis


def request_user_or_none(request):
    user = getattr(request, 'user', None)
    return user if getattr(user, 'is_authenticated', False) else None


class RecoveryStatusViewSet(viewsets.ModelViewSet):
    """Recovery status API."""
    queryset = RecoveryStatus.objects.all()
    serializer_class = RecoveryStatusSerializer
    filterset_fields = ['is_processed']
    ordering_fields = ['created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        user = request_user_or_none(self.request)
        serializer.save(user=user)

    @action(detail=False, methods=['get'])
    def daily_status(self, request):
        """Get today's latest recovery status, or a safe default."""
        user = request_user_or_none(request)
        today = timezone.localdate()
        status = RecoveryStatus.objects.filter(
            user=user,
            created_at__date=today,
        ).order_by('-created_at').first()

        return Response({
            'status': 'ok' if status else 'no_recent_recovery_log',
            'recovery_score': float(status.recovery_score) if status else None,
            'recommendation': status.recommendation if status else None,
            'reasoning': status.reasoning if status else 'No recovery data logged today.',
            'tips': status.tips if status else ['Hydrate well', 'Warm up before training', 'Prioritize sleep'],
            'last_workout': status.workout_completed.name if status and status.workout_completed else None,
        })

    @action(detail=False, methods=['post'])
    def analyze(self, request):
        """Analyze recovery from supplied workout/recovery metrics."""
        analysis = call_ollama_recovery_analysis(
            workout_name=request.data.get('workout_name', 'Workout'),
            duration_minutes=int(request.data.get('duration_minutes', 45)),
            intensity=float(request.data.get('intensity', 0.6)),
            recent_workload=float(request.data.get('recent_workload', 0)),
            sleep_quality=float(request.data.get('sleep_quality', request.data.get('sleep_hours', 8))),
            hrv_trend_score=float(request.data.get('hrv_score', 70)),
        )
        if not analysis:
            return Response({'detail': 'Recovery assessment unavailable. No score was saved.'}, status=503)
        recovery = RecoveryStatus.objects.create(
            user=request_user_or_none(request),
            sleep_hours=request.data.get('sleep_hours', 8.0),
            hrv_score=request.data.get('hrv_score', 70.0),
            mood=request.data.get('mood', 'neutral'),
            energy_level=request.data.get('energy_level', 7.0),
            recovery_score=analysis.get('recovery_score', 75.0),
            recommendation=analysis.get('recommendation', 'normal_training'),
            reasoning=analysis.get('reasoning', 'Rule-based recovery fallback.'),
            tips=analysis.get('tips', ['Stay hydrated']),
            is_processed=True,
        )
        return Response(RecoveryStatusSerializer(recovery).data)

    @action(detail=True, methods=['post'])
    def log_metrics(self, request, pk=None):
        recovery = self.get_object()
        recovery.sleep_hours = request.data.get('sleep_hours', recovery.sleep_hours)
        recovery.hrv_score = request.data.get('hrv_score', recovery.hrv_score)
        recovery.mood = request.data.get('mood', recovery.mood)
        recovery.energy_level = request.data.get('energy_level', recovery.energy_level)
        recovery.save()
        return Response(RecoveryStatusSerializer(recovery).data)

    @action(detail=False, methods=['get'])
    def history(self, request):
        limit = int(request.query_params.get('limit', 30))
        history = self.get_queryset().order_by('-created_at')[:limit]
        return Response({'history': RecoveryStatusSerializer(history, many=True).data})


class RecoveryRecommendationViewSet(viewsets.ModelViewSet):
    """AI-generated recovery recommendations."""
    queryset = RecoveryRecommendation.objects.all()
    serializer_class = RecoveryRecommendationSerializer
    filterset_fields = ['recommended_action']
    ordering_fields = ['created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = request_user_or_none(self.request)
        return queryset.filter(user=user) if user else queryset

    def perform_create(self, serializer):
        serializer.save(user=request_user_or_none(self.request))

    @action(detail=False, methods=['get'])
    def recent(self, request):
        limit = int(request.query_params.get('limit', 10))
        recommendations = self.get_queryset().order_by('-created_at')[:limit]
        return Response({
            'count': len(recommendations),
            'recommendations': RecoveryRecommendationSerializer(recommendations, many=True).data,
        })
