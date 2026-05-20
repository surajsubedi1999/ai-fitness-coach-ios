"""
URL configuration for AI Fitness App
"""
from django.contrib import admin
from django.urls import path, include
from django.http import JsonResponse
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny

@api_view([])
@permission_classes([AllowAny])
def health_check(request):
    """Health check endpoint"""
    return JsonResponse({"status": "healthy", "app": "ai-fitness-coach"})

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/health/", health_check),
    path("api/", include("apps.fitness.urls")),
    path("api/", include("apps.social.urls")),
    path("api/", include("apps.gamification.urls")),
]
