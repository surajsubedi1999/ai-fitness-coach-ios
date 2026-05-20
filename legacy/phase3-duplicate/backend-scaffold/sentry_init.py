"""
Sentry Integration - Backend Setup
AI Fitness App - Phase 3
"""
import os
import logging

# Get Sentry DSN from environment or use placeholder
SENTRY_DSN = os.getenv("SENTRY_DSN", "https://examplePublicKey@o0.ingest.sentry.io/0")

def configure_sentry():
    """Initialize Sentry SDK for Django backend."""
    try:
        import sentry_sdk
        from sentry_sdk.integrations.django import DjangoIntegration

        sentry_sdk.init(
            dsn=SENTRY_DSN,
            integrations=[DjangoIntegration()],
            traces_sample_rate=1.0,
            send_default_pii=False,
            environment=os.getenv("DJANGO_ENV", "production"),
            release=f"{os.getenv('APP_NAME', 'ai-fitness-coach')}@{os.getenv('RELEASE', '1.0.0')}"
        )
        logging.info("Sentry SDK initialized successfully")
        return True
    except ImportError:
        logging.warning("sentry_sdk not installed - skipping integration")
        return False
    except Exception as e:
        logging.error(f"Sentry initialization failed: {e}")
        return False

if __name__ == "__main__":
    configure_sentry()
