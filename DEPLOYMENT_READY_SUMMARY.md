# AI Fitness Coach — Deployment Readiness Summary

Updated: 2026-05-20

## Canonical Project

The active app is one merged project:

- iOS app: `FitnessDailySwiftUI.xcodeproj`
- iOS source: `FitnessDailySwiftUI/`
- Backend: `backend/`

The duplicate generated Phase 3 shell is preserved for reference only:

- `legacy/phase3-duplicate/AIFitness/`
- `legacy/phase3-duplicate/ai-fitness.xcodeproj/`
- `legacy/phase3-duplicate/backend-scaffold/`
- `legacy/phase3-duplicate/docs/`

Do not use the legacy duplicate as the active app/backend.

## Current Product Foundation

- App launches to a dedicated Login/Register screen.
- Home tabs only appear after authenticated token restore/login/register.
- Django token auth stores data user-wise.
- Dashboard shows account sync counts from `/api/sync/status/`.
- Coach chat persists in Django via `AIChatMessage`.
- Coach chat uses local Ollama `qwen3.5:latest` with `think: false`.
- No paid OpenAI call path was added.
- Swift UI user-facing copy was cleaned to product terms like “Fitness Daily”, “Coach”, and “Account Sync”.

## Major Work Completed

### iOS

- `FitnessDailySwiftUI/App/FitnessDailyApp.swift`
  - Starts at `AppShellView()`.
  - Applies light/dark/system theme preference.
- `FitnessDailySwiftUI/App/AppShellView.swift`
  - Restores saved token or shows Login/Register.
  - Only shows tabs after auth bootstrap.
- `FitnessDailySwiftUI/Views/Auth/AuthView.swift`
  - Dedicated launch Login/Register UI.
  - Register helper text and local 8-character password validation.
- `FitnessDailySwiftUI/App/RootTabView.swift`
  - Main tab shell with Coach tab.
  - Sync loop starts only when authenticated.
  - Pulls Django data before demo seeding.
- `FitnessDailySwiftUI/Services/AccountSession.swift`
  - Token session, auth calls, sync status, readable DRF error parsing.
- `FitnessDailySwiftUI/Services/DjangoAPIClient.swift`
  - Sends `Authorization: Token <token>`.
- `FitnessDailySwiftUI/Services/AICoachService.swift`
  - Typed client for workout plans, exercise library, challenges, badges, and chat.
- `FitnessDailySwiftUI/Views/Coach/CoachView.swift`
  - Coach chat UI, workout generator, plans, library, challenges, badges.
- `FitnessDailySwiftUI/Views/Dashboard/DashboardView.swift`
  - Account Sync status/counts.
- `FitnessDailySwiftUI/Theme/FitnessTheme.swift`
  - Theme primitives and reusable `productCard()` modifier.

### Backend

- Restored/fixed `backend/fitness/models.py` after an earlier overwrite.
- Added Phase 2/advanced models:
  - workout plans, exercise library, sessions
  - friends, challenges, leaderboards
  - streaks, badges, achievements
- Added token auth and auth endpoints:
  - `POST /api/auth/register/`
  - `POST /api/auth/login/`
  - `GET /api/auth/me/`
  - `POST /api/auth/logout/`
- Core sync endpoints now filter/write by authenticated `request.user`.
- Added sync status:
  - `GET /api/sync/status/`
- Added persisted Coach chat:
  - `GET /api/coach/chat/`
  - `POST /api/coach/chat/`
- Added local Ollama service:
  - `backend/fitness/services/ollama.py`
  - model `qwen3.5:latest`
  - `think: false`
- Added seed command:
  - `python manage.py seed_market_data`
- Fixed route ordering so `/api/exercises/library/` is not swallowed by `/api/exercises/{id}/`.
- Cleaned requirements and backend settings.

## Important Endpoints

```text
GET  /api/health/
POST /api/auth/register/
POST /api/auth/login/
GET  /api/auth/me/
POST /api/auth/logout/
GET  /api/sync/status/
GET  /api/coach/chat/
POST /api/coach/chat/
GET/POST /api/workouts/
GET/POST /api/meals/
GET/POST /api/goals/
GET/POST /api/daily-activities/
GET/POST /api/workout-plans/
POST /api/workout-plans/generate/
GET /api/exercises/library/
GET /api/badges/
```

Authenticated user data endpoints require:

```text
Authorization: Token <token>
```

## Register 400 Fix

Observed issue: app showed generic “please try again” while Django logged `Bad Request: /api/auth/register/`.

Root cause: backend requires password length >= 8, while the UI had been enabled for any non-empty password.

Fix:

- Swift validates register password length before POST.
- Register screens show: “Use at least 8 characters for your password.”
- Backend serializer returns the same friendly message.
- Swift parses DRF field errors into readable messages.

Verified:

```text
POST /api/auth/register/ password "123"      -> 400 friendly password message
POST /api/auth/register/ password "12345678" -> 201 token/user/counts
```

## Local Run

Backend:

```bash
cd /Users/suraj/Desktop/AI_Fitness/ai-fitness-coach-ios/backend
source venv/bin/activate
python manage.py migrate
python manage.py seed_market_data
python manage.py runserver
```

Ollama:

```bash
ollama ps
curl -s http://127.0.0.1:11434/api/tags | head
```

Open iOS:

```bash
cd /Users/suraj/Desktop/AI_Fitness/ai-fitness-coach-ios
open FitnessDailySwiftUI.xcodeproj
```

## Verification Passed

Latest command set used:

```bash
cd /Users/suraj/Desktop/AI_Fitness/ai-fitness-coach-ios
plutil -lint FitnessDailySwiftUI.xcodeproj/project.pbxproj
swiftc -parse $(find FitnessDailySwiftUI -name '*.swift' ! -name 'DjangoAPIClient-Fixed.swift' | sort)
swiftc -typecheck FitnessDailySwiftUI/Services/AccountSession.swift
swiftc -typecheck FitnessDailySwiftUI/Theme/FitnessTheme.swift FitnessDailySwiftUI/Services/AccountSession.swift FitnessDailySwiftUI/Views/Auth/AuthView.swift
swiftc -typecheck FitnessDailySwiftUI/Theme/FitnessTheme.swift FitnessDailySwiftUI/Services/AccountSession.swift FitnessDailySwiftUI/Services/AICoachService.swift FitnessDailySwiftUI/Views/Coach/CoachView.swift
cd backend
source venv/bin/activate
python manage.py check
python -m compileall -q manage.py config fitness
pip check
```

API smoke checks passed for:

- register/login
- short-password register error
- valid register success
- user-wise workout isolation
- sync status counts
- local Ollama Coach chat persistence

## Known Blocker

Full iOS simulator build could not be verified because the Mac has Command Line Tools selected instead of full Xcode:

```text
xcode-select: error: tool 'xcodebuild' requires Xcode, but active developer directory '/Library/Developer/CommandLineTools' is a command line tools instance
```

Do not claim full simulator build passed until full Xcode is selected and `xcodebuild` is rerun.

## Remaining Production Hardening

Before public/App Store launch:

- Switch from local SQLite to production PostgreSQL.
- Configure HTTPS, production `SECRET_KEY`, `DEBUG=False`, and production hosts.
- Harden token/session storage and refresh/session UX.
- Add onboarding, subscriptions, notifications, and App Store QA.
- Run full Xcode simulator/device build once Xcode is selected.
- Add automated backend tests and iOS UI/snapshot smoke tests.
