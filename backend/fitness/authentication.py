import hashlib
import secrets
from datetime import timedelta

from django.utils import timezone
from rest_framework.authentication import TokenAuthentication
from rest_framework.exceptions import AuthenticationFailed

from .models import DeviceSession


def issue_session(user):
    key = secrets.token_hex(32)
    DeviceSession.objects.filter(user=user, expires_at__lte=timezone.now()).delete()
    DeviceSession.objects.create(user=user, digest=hashlib.sha256(key.encode()).hexdigest(),
                                 expires_at=timezone.now() + timedelta(days=90))
    return key


class DeviceAuthentication(TokenAuthentication):
    def authenticate_credentials(self, key):
        if len(key) == 40:  # Existing DRF clients retain access until logout.
            return super().authenticate_credentials(key)
        session = DeviceSession.objects.select_related('user').filter(
            digest=hashlib.sha256(key.encode()).hexdigest(), expires_at__gt=timezone.now(), user__is_active=True
        ).first()
        if session is None:
            raise AuthenticationFailed('Session expired. Sign in again.')
        return session.user, session
