# FitnessDaily Django Backend

Django REST Framework backend for the `FitnessDailySwiftUI` app.

## Quick Start

From the repo root:

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py runserver
```

Then open:

- API root: <http://127.0.0.1:8000/api/>
- Admin: <http://127.0.0.1:8000/admin/>

If your terminal already shows `(venv)`, just run:

```bash
pip install -r requirements.txt
python manage.py migrate
python manage.py runserver
```

## Verification

```bash
python manage.py check
python manage.py makemigrations --check --dry-run
python manage.py migrate --check
python manage.py test
```

## API Endpoints

The backend models mirror the current SwiftData models in `FitnessDailySwiftUI/Models`.

| SwiftUI model | Django model | Endpoint |
| --- | --- | --- |
| `Workout.swift` | `Workout` | `/api/workouts/` |
| `Exercise.swift` | `Exercise` | `/api/exercises/` |
| `Meal.swift` | `Meal` | `/api/meals/` |
| `FitnessGoal.swift` | `FitnessGoal` | `/api/goals/` |
| `DailyActivity.swift` | `DailyActivity` | `/api/daily-activities/` |

## Main Fields

### Workout

- `name`
- `type`
- `duration_minutes`
- `calories_burned`
- `date`
- `is_favorite`

### Exercise

- `workout` optional
- `name`
- `sets`
- `reps`

### Meal

- `name`
- `type`
- `calories`
- `protein`
- `carbs`
- `fat`
- `date`

### FitnessGoal

- `title`
- `goal_description`
- `target_value`
- `current_value`
- `unit`
- `type`
- `start_date`
- `end_date`
- `is_completed`
- `progress` read-only

### DailyActivity

- `date`
- `steps`
- `active_minutes`
- `calories_burned`
- `distance_kilometers`

## SwiftUI JSON Note

DRF returns snake_case JSON fields, for example `duration_minutes` and `calories_burned`.

In Swift, use:

```swift
let decoder = JSONDecoder()
decoder.keyDecodingStrategy = .convertFromSnakeCase

let encoder = JSONEncoder()
encoder.keyEncodingStrategy = .convertToSnakeCase
```

That lets Swift keep property names like `durationMinutes` and `caloriesBurned`.
