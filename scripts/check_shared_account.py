"""Run with uv run --python 3.11 --no-project --with pgserver --with-requirements backend/requirements.txt python scripts/check_shared_account.py"""
import os
import secrets
import subprocess
import sys
import tempfile
import threading
from pathlib import Path
from wsgiref.simple_server import make_server

import pgserver
import psycopg

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'backend'))
with tempfile.TemporaryDirectory() as tmp:
    pg = pgserver.get_server(Path(tmp) / 'db')
    try:
        with psycopg.connect(pg.get_uri()) as db:
            assert db.info.host.startswith('/'), 'Expected an isolated Unix socket'
            os.environ.update(PGHOST=db.info.host, PGPORT=str(db.info.port), PGDATABASE=db.info.dbname,
                              PGUSER=db.info.user, PGPASSWORD='', DJANGO_SECRET_KEY=secrets.token_urlsafe(64),
                              DJANGO_ALLOWED_HOSTS='127.0.0.1', DJANGO_SETTINGS_MODULE='config.production')
        from django.core.management import call_command
        from django.core.wsgi import get_wsgi_application
        from django.test.utils import override_settings
        from django.db import connections
        import django
        from django.conf import settings
        settings.REST_FRAMEWORK = {**settings.REST_FRAMEWORK, 'PAGE_SIZE': 1}
        django.setup()
        # Subdomain HSTS and preload depend on domain ownership; report both without opting in.
        call_command('check', deploy=True)
        from django.core.checks import run_checks
        unexpected = [m.id for m in run_checks(include_deployment_checks=True) if m.id not in ('security.W005', 'security.W021')]
        if unexpected:
            raise RuntimeError(unexpected)
        call_command('migrate', interactive=False, verbosity=0)
        with override_settings(SECURE_SSL_REDIRECT=False):
            binary = str(Path(tmp) / 'shared-account')
            subprocess.run(['swiftc', 'ios/FitnessDailySwiftUI/Services/DjangoAPIClient.swift', 'ios/Tests/SharedAccount.swift', '-o', binary], cwd=root, check=True)
            with make_server('127.0.0.1', 0, get_wsgi_application()) as http:
                worker = threading.Thread(target=http.serve_forever, daemon=True)
                worker.start()
                try:
                    subprocess.run(['./gradlew', '--offline', ':app:testDebugUnitTest', '--rerun-tasks'], cwd=root/'android', check=True,
                                   env=dict({k: v for k, v in os.environ.items() if not k.startswith(('PG', 'DJANGO_'))}, REPSPROUT_TEST_PORT=str(http.server_port), REPSPROUT_SWIFT_CHECK=binary))
                finally:
                    http.shutdown()
                    worker.join()
        connections.close_all()
    finally:
        pg.cleanup()
