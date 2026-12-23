"""Select explicitly with DJANGO_SETTINGS_MODULE=config.production behind HTTPS."""
import os
from django.core.exceptions import ImproperlyConfigured
from .settings import *  # noqa: F403

DEBUG = False
SECRET_KEY = os.environ['DJANGO_SECRET_KEY']
ALLOWED_HOSTS = [v.strip() for v in os.environ['DJANGO_ALLOWED_HOSTS'].split(',') if v.strip()]
if not ALLOWED_HOSTS or '*' in ALLOWED_HOSTS or len(SECRET_KEY) < 50:
    raise ImproperlyConfigured('Set explicit hosts and a strong Django secret.')
SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 3600
SESSION_COOKIE_SECURE = CSRF_COOKIE_SECURE = True
CORS_ALLOW_ALL_ORIGINS = False
if 'django.middleware.csrf.CsrfViewMiddleware' not in MIDDLEWARE:
    MIDDLEWARE = [*MIDDLEWARE, 'django.middleware.csrf.CsrfViewMiddleware']
# Do not cover unrelated subdomains or commit to preload without domain review.
SECURE_HSTS_INCLUDE_SUBDOMAINS = os.getenv('DJANGO_HSTS_SUBDOMAINS') == '1'
SECURE_HSTS_PRELOAD = SECURE_HSTS_INCLUDE_SUBDOMAINS and os.getenv('DJANGO_HSTS_PRELOAD') == '1'
if 'django.middleware.clickjacking.XFrameOptionsMiddleware' not in MIDDLEWARE:
    MIDDLEWARE = [*MIDDLEWARE, 'django.middleware.clickjacking.XFrameOptionsMiddleware']
