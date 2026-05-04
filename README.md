# FitnessDaily SwiftUI

This is the SwiftUI migration starter for the existing Android `FitnessDaily_G2` app.

Open this project in Xcode:

```text
FitnessDailySwiftUI.xcodeproj
```

## Current Scope

- SwiftUI tab-based app shell
- Dashboard
- Workouts list and add-workout flow
- Nutrition list and add-meal flow
- Progress and goals flow
- Settings screen
- SwiftData persistence for workouts, meals, goals, and daily activity
- First-launch seed data for demo usability
- HealthKit read-only sync for today's steps, active energy, exercise minutes, and distance

## Django Backend

A Django REST Framework backend lives in `backend/` and mirrors the current SwiftData models: workouts, exercises, meals, fitness goals, and daily activity.

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py runserver
```

API root: `http://127.0.0.1:8000/api/`

See `backend/README.md` for endpoints, model fields, and verification commands.

## Next Migration Steps

1. Accept the Xcode license if this Mac asks for it.
2. Run the app on an iPhone simulator.
3. Test Apple Health sync on a physical iPhone.
4. Add Apple Watch workout tracking.
5. Add Swift API client for the Django backend.

## Verification Done

- Created an iOS app target in `FitnessDailySwiftUI.xcodeproj`.
- Added all SwiftUI files to the target sources phase.
- Validated `project.pbxproj` syntax with `plutil`.
- Built successfully with SwiftData using:

```text
xcodebuild -project FitnessDailySwiftUI.xcodeproj -scheme FitnessDailySwiftUI -destination generic/platform=iOS -derivedDataPath ./DerivedData CODE_SIGNING_ALLOWED=NO build
```
