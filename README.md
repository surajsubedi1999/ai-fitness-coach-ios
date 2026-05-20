# Fitness Daily / AI Fitness Coach

Canonical merged iOS + Django project for Suraj's fitness app.

## Active Project

Open this project in Xcode:

```text
FitnessDailySwiftUI.xcodeproj
```

Active source folders:

- `FitnessDailySwiftUI/` — SwiftUI app with SwiftData, HealthKit, account-gated sync, Coach tab, and light/dark theme support
- `backend/` — Django REST API for auth, user-wise fitness sync, exercise library, workout generation, social/gamification scaffolding, and persisted coach chat

Reference-only legacy files live under:

```text
legacy/phase3-duplicate/
```

Do **not** use `legacy/phase3-duplicate/ai-fitness.xcodeproj` or legacy backend scaffold files as the active app/backend.

## Current Product State

- App launches to Login/Register first.
- Home tabs appear only after authenticated token restore/login/register.
- Django token auth stores workouts, meals, goals, health activity, generated plans, and chat per user.
- Dashboard shows Account Sync counts from Django.
- Coach chat persists in Django and uses local Ollama `qwen3.5:latest` through the backend.
- No paid OpenAI call path was added.

## Backend

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py seed_market_data
python manage.py runserver
```

API base:

```text
http://127.0.0.1:8000/api/
```

Health check:

```text
GET /api/health/
```

## Auth + Sync Endpoints

```text
POST /api/auth/register/
POST /api/auth/login/
GET  /api/auth/me/
POST /api/auth/logout/
GET  /api/sync/status/
GET  /api/coach/chat/
POST /api/coach/chat/
```

Authenticated requests use:

```text
Authorization: Token <token>
```

## Local Coach Model

The backend calls local Ollama:

```text
qwen3.5:latest
```

Check Ollama:

```bash
ollama ps
curl -s http://127.0.0.1:11434/api/tags | head
```

Important: keep `think: false` in `backend/fitness/services/ollama.py`; it prevents empty/slow responses from local Qwen.

## Verification

From repo root:

```bash
plutil -lint FitnessDailySwiftUI.xcodeproj/project.pbxproj
swiftc -parse $(find FitnessDailySwiftUI -name '*.swift' ! -name 'DjangoAPIClient-Fixed.swift' | sort)
swiftc -typecheck FitnessDailySwiftUI/Services/AccountSession.swift
swiftc -typecheck FitnessDailySwiftUI/Theme/FitnessTheme.swift FitnessDailySwiftUI/Services/AccountSession.swift FitnessDailySwiftUI/Views/Auth/AuthView.swift
swiftc -typecheck FitnessDailySwiftUI/Theme/FitnessTheme.swift FitnessDailySwiftUI/Services/AccountSession.swift FitnessDailySwiftUI/Services/AICoachService.swift FitnessDailySwiftUI/Views/Coach/CoachView.swift
cd backend && source venv/bin/activate && python manage.py check && python -m compileall -q manage.py config fitness && pip check
```

Full simulator build requires full Xcode selected with `xcode-select`, not only Command Line Tools.

## Manual App Test

1. Start backend and Ollama.
2. Open `FitnessDailySwiftUI.xcodeproj`.
3. Register with a password of at least 8 characters.
4. Confirm Home appears only after auth.
5. Add a workout/meal/goal.
6. Tap Settings → Sync Progress Now, or wait for the sync loop.
7. Confirm Dashboard Account Sync counts update.
8. Ask Coach a question.
9. Reset/reinstall app, log in again, and confirm server data/chat returns.

## Known Local Blocker

Full `xcodebuild` simulator validation is blocked on this Mac until full Xcode is selected:

```text
xcode-select: error: tool 'xcodebuild' requires Xcode, but active developer directory '/Library/Developer/CommandLineTools' is a command line tools instance
```

See `DEPLOYMENT_READY_SUMMARY.md` for the detailed handoff.
