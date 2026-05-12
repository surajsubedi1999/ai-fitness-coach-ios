# Developer Mega Prompt: AI Fitness App Feature Implementation

## 📋 Project Context

**Repository:** `/Users/suraj/Desktop/AI_Fitness/ai-fitness-coach-ios/`
**iOS App:** `FitnessDailySwiftUI/`
**Backend:** `backend/` (Django)
**API Root:** `http://127.0.0.1:8000/api/`

---

## 🎯 Current Focus: Phase 1 Core AI Features

**Build These Features in Priority Order:**
1. **Smart Recovery Assistant** - Post-workout recovery recommendations
2. **AI Nutrition Coach** - Dynamic meal planning and macro tracking
3. **Fitness Insights Dashboard** - Performance analytics and trends

---

## 🔧 Implementation Plan

### **Feature 1: Smart Recovery Assistant** 🔄

**Purpose:** Prevent overtraining and accelerate progress by intelligently recommending recovery actions after workouts.

**Backend (Django):**
```python
# Models
class Workout(models.Model):
    # id, user, name, duration, intensity, equipment, date, completed

class RecoveryLog(models.Model):
    # user, workout (FK), sleep_hours, hrv, mood, energy_level, actual_recovery
    # created_at, updated_at

class RecoveryRecommendation(models.Model):
    # id, user, workout (FK), recommended_action, reason, confidence_score, created_at
    # action types: rest_day, light_mobility, normal_training, deload_week

# API Endpoints
POST /api/workouts/complete/          # Log completed workout, trigger recovery analysis
POST /api/workouts/complete/          # Returns recovery score + recommendations
GET  /api/recovery/                    # Get daily recovery status
POST /api/recovery/log/               # Log recovery metrics (sleep, mood, etc.)
GET  /api/recovery/history/           # Historical recovery data for trends
```

**iOS Integration (SwiftUI):**
```swift
// HealthKit Integration
func monitorWorkoutCompletion() {
    // Watch for workout completion in HealthKit
    // Call /api/workouts/complete/ immediately after detection
}

// Display Recovery Status
struct RecoveryStatusView: View {
    let recoveryScore: Float
    let recommendation: Recommendation
    let workoutHistory: [Workout]
    
    var body: some View {
        // Show recovery score gauge
        // Display recommendation with reasoning
        // Show history trend chart
    }
}

// Sync Recovery Data
func syncToHealthKit(recoveryLog: RecoveryLog) {
    // Write sleep, HRV, and recovery score to HealthKit
}
```

**Recovery Algorithm Logic (Ollama LLM + Fallback Rules):**
```python
import requests
import os

def call_ollama(prompt: str) -> dict:
    """Call local Ollama qwen3.5:latest for AI reasoning"""
    try:
        response = requests.post(
            "http://localhost:11434/api/generate",
            json={
                "model": os.getenv("OLLM_MODEL", "qwen3.5:latest"),
                "prompt": prompt,
                "stream": False
            }
        )
        if response.status_code == 200:
            data = response.json()
            return {"response": data.get("response", ""), "error": None}
        else:
            return {"response": "", "error": f"HTTP {response.status_code}"}
    except Exception as e:
        return {"response": "", "error": str(e)}

def call_ollama_recovery_analysis(workout: Workout, user: User) -> dict:
    """
    Call Ollama to analyze recovery and generate personalized recommendation.
    Falls back to rule-based logic if Ollama is unavailable.
    """
    prompt = f"""Analyze this workout completion for recovery:
- Workout: {workout.name}, {workout.duration} min, intensity {workout.intensity}
- Recent workload (last 7 days): {sum(w.intensity * w.duration for w in user.workouts[-7:])} workload points
- Sleep quality: {user.last_7_days_sleep_average} hours avg
- HRV trend: {user.hrv_trend_score or 'N/A'}

Provide JSON response:
{{
  "recovery_score": <number 0-100>,
  "recommendation": "<rest_day|light_mobility|normal_training|increase_intensity>",
  "reasoning": "<brief explanation>",
  "tips": ["<tip1>", "<tip2>"]
}}
"""
    
    result = call_ollama(prompt)
    
    if result["error"] is None and result["response"]:
        try:
            analysis = eval(result["response"])
            return analysis
        except:
            pass
    
    # Fallback to rule-based logic if Ollama unavailable
    recent_volume = sum(w.intensity * w.duration for w in user.workouts[-7:])
    sleep_score = user.last_7_days_sleep_average / 8.0
    hrv_score = user.hrv_trend_score or 70
    
    score = (100 - min(recent_volume, 100) * 0.3) + (sleep_score * 40) + (hrv_score * 30)
    score = max(0, min(100, score))
    
    if score < 40:
        action = "rest_day"
        reasoning = "High recent workload and/or poor sleep - prioritize recovery"
    elif score < 60:
        action = "light_mobility"
        reasoning = "Moderate recovery - light active recovery recommended"
    elif score < 80:
        action = "normal_training"
        reasoning = "Good recovery - can proceed with normal training"
    else:
        action = "increase_intensity"
        reasoning = "Excellent recovery - consider progressive overload"
    
    return {
        "recovery_score": round(score, 1),
        "recommendation": action,
        "reasoning": reasoning,
        "tips": ["Stay hydrated", "Get 7-9 hours sleep", "Light stretching"]
    }
```

**Deliverables:**
- [ ] Django models for workout, recovery log, recommendations
- [ ] API endpoints with request/response schemas (OpenAPI/Swagger)
- [ ] HealthKit integration code for sleep/HRV data
- [ ] iOS UI component for recovery status display
- [ ] Unit tests for recovery algorithm (mock HealthKit data)
- [ ] Integration tests for full workflow
- [ ] API documentation

---

### **Feature 2: AI Nutrition Coach** 🍎

**Purpose:** Dynamic meal planning that adapts to workout data and learns user preferences over time.

**Backend (Django):**
```python
# Models
class MealPlan(models.Model):
    # user, day_of_week, meals (JSON or related models), created_at

class Meal(models.Model):
    # name, calories, protein, carbs, fat, image, recipe (JSON), user_rating

class DailyLog(models.Model):
    # user, date, meals (JSON or FKs), missed_meals, notes

class MacroBurn(models.Model):
    # user, workout (FK), calories_burned, protein_burned, carbs_burned, fat_burned, date

# API Endpoints
POST /api/meal/plans/                 # Generate meal plan based on goals
POST /api/meal/log/                   # Log meals (manual entry)
GET  /api/meal/suggestions/           # Recipe recommendations
POST /api/macros/burned/              # Sync calories burned from workouts
GET  /api/macros/daily-budget/        # Get today's budget and progress
DELETE /api/meal/{id}/                # Mark meal as disliked
```

**iOS Integration (SwiftUI):**
```swift
// Meal Plan View
struct MealPlanView: View {
    let dailyPlan: [Meal]
    
    var body: some View {
        ScrollView {
            ForEach(dailyPlan) { meal in
                MealCardView(meal: meal, onTapLike: likeMeal, onTapDislike: dislikeMeal)
            }
        }
    }
}

// Meal Logging
struct MealLogView: View {
    @State private var selectedMeals: [String] = []
    
    var body: some View {
        // Manual entry UI
        // Suggest meals based on budget and preferences
    }
}

// HealthKit Sync
func syncCalorieBurn() {
    // Request CalorieTypeBurned permission
    // Read from HealthKit daily summary
    // Adjust calorie budget dynamically
}
```

**Nutrition Algorithm Logic (Ollama LLM for Personalization):**
```python
def generate_daily_budget(user: User, workout_burn: int) -> dict:
    """
    Calculate dynamic calorie and macro targets using Ollama for personalized adjustments.
    Falls back to standard formulas if Ollama unavailable.
    """
    prompt = f"""Calculate personalized nutrition targets:
- User: {user.username}, goal: {user.goal}
- BMR: {calculate_bmr(user.height, user.weight, user.age, user.gender)}
- Workout burn: {workout_burn} cal
- Last 7 days weight: {', '.join(str(w.weight) for w in user.weight_history[-7:])} kg
- Dietary preferences: {', '.join(user.preferences) or 'none'}
- Disliked foods: {', '.join(user.disliked_foods) or 'none'}

Provide JSON response:
{{
  "target_calories": <number>,
  "protein_grams": <number>,
  "carbs_grams": <number>,
  "fat_grams": <number>,
  "meal_slots": ["<meal1>", "<meal2>", "<snack1>", "<snack2>"],
  "reasoning": "<explanation>"
}}
"""
    
    result = call_ollama(prompt)
    
    if result["error"] is None and result["response"]:
        try:
            budget = eval(result["response"])
            return budget
        except:
            pass
    
    # Fallback to standard formulas
    bmr = calculate_bmr(user.height, user.weight, user.age, user.gender)
    tdee = bmr + workout_burn
    
    if user.goal == "lose_weight":
        target_calories = tdee * 0.8
    elif user.goal == "gain_muscle":
        target_calories = tdee * 1.1
    else:
        target_calories = tdee
    
    protein_grams = target_calories * 0.3 / 4
    carbs_grams = target_calories * 0.45 / 4
    fat_grams = target_calories * 0.25 / 9
    
    return {
        "target_calories": int(target_calories),
        "protein_grams": int(protein_grams),
        "carbs_grams": int(carbs_grams),
        "fat_grams": int(fat_grams),
        "meal_slots": ["breakfast", "lunch", "dinner", "snack"],
        "reasoning": "Standard calculation"
    }

def recommend_recipes(user: User, available_ingredients: list[str], budget: float) -> list[dict]:
    """
    Recommend recipes using Ollama for personalized suggestions based on preferences.
    """
    prompt = f"""Recommend recipes for:
- User goal: {user.goal}
- Available ingredients: {', '.join(available_ingredients)}
- Budget per meal: {budget:.2f}
- Dietary restrictions: {user.restrictions or 'none'}
- Preferred cuisines: {user.preferred_cuisines or 'none'}
- Disliked ingredients: {', '.join(user.disliked_foods) or 'none'}

Return top 5 recipe suggestions in JSON:
[
  {{
    "name": "<recipe name>",
    "calories": <number>,
    "protein": <number>,
    "carbs": <number>,
    "fat": <number>,
    "ingredients": ["<ing1>", "<ing2>"],
    "instructions": "<brief steps>",
    "cuisine": "<type>"
  }},
  ...
]
"""
    
    result = call_ollama(prompt)
    
    if result["error"] is None and result["response"]:
        try:
            recipes = eval(result["response"])
            return recipes[:5]  # Top 5
        except:
            pass
    
    # Fallback: return sample recipes from database
    return get_top_recipes_from_db(user.preferences, user.disliked_foods, budget)[:5]
```

**Deliverables:**
- [ ] Meal planning algorithm (Python)
- [ ] Recipe database (JSON file + Django ORM models)
- [ ] iOS meal logging UI components
- [ ] Budget adjustment logic based on workout data
- [ ] Unit tests for macro calculations
- [ ] Recipe database with at least 50 diverse recipes
- [ ] API documentation for nutrition endpoints

---

### **Feature 3: Fitness Insights Dashboard** 📊

**Purpose:** Transform raw workout data into actionable insights that motivate and guide training decisions.

**Backend (Django):**
```python
# Analytics Models
class Insight(models.Model):
    # user, metric, value, trend, explanation, created_at

class Goal(models.Model):
    # user, title, metric, target, current, percentage_complete, status, created_at

# API Endpoints
GET  /api/insights/weekly/            # Week-over-week performance
GET  /api/insights/trends/            # Long-term trends (30/60/90 days)
POST /api/insights/goals/             # Set and track goals
GET  /api/insights/workout-effectiveness/  # Which exercises work best
GET  /api/insights/recovery-correlation/ # Recovery vs performance analysis
```

**iOS Integration (SwiftUI):**
```swift
import SwiftUI
import Charts

// Dashboard View
struct DashboardView: View {
    let weeklyInsights: [Insight]
    let longTermTrends: [Trend]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Strength Days Insight
                HStack {
                    VStack {
                        Text("Strongest Days")
                            .font(.headline)
                        strengthChart
                        Text("Tuesdays & Thursdays")
                            .foregroundColor(.green)
                    }
                }
                
                // Goal Progress
                ForEach(goals) { goal in
                    GoalProgressCard(goal: goal)
                }
                
                // Weekly Summary
                WeeklySummaryCard(weeklyInsights)
            }
        }
    }
}

// Strength Chart
private var strengthChart: some View {
    Chart(longTermTrends) { trend in
        BarMark(
            x: .value("Day", trend.day),
            y: .value("Score", trend.score)
        )
        .cornerRadius(8)
        .foregroundStyle(.gradient)
    }
    .frame(height: 200)
}
```

**Insight Generation Logic (Ollama LLM for Actionable Insights):**
```python
def generate_insights(user: User, period_days: int = 7) -> list[dict]:
    """
    Generate actionable insights from workout data using Ollama.
    Falls back to rule-based analysis if Ollama unavailable.
    """
    workouts = user.workouts.filter(created_at__gte=timezone.now() - timedelta(days=period_days))
    
    # Aggregate raw metrics
    workouts_by_day = {}
    exercise_totals = {}
    recent_workouts_list = []
    
    for w in workouts:
        day = w.created_at.strftime("%A")
        workouts_by_day[day] = workouts_by_day.get(day, 0) + w.intensity
        
        for exercise in w.exercises:
            key = f"{exercise.name} + {exercise.sets} sets"
            exercise_totals[key] = exercise_totals.get(key, 0) + exercise.rpe
        
        recent_workouts_list.append(w)
    
    # Call Ollama for insights
    prompt = f"""Analyze fitness data and provide insights:
- Best days by intensity: {dict(sorted(workouts_by_day.items(), key=lambda x: x[1], reverse=True)[:2])}
- Exercise effectiveness: {dict(sorted(exercise_totals.items(), key=lambda x: x[1], reverse=True)[:3])}
- Recent workouts: {len(recent_workouts_list)} in last {period_days} days

Generate 3-5 actionable insights in JSON:
[
  {{
    "title": "<insight title>",
    "message": "<actionable message>",
    "chart_data": [...],
    "actionable": "<specific recommendation>"
  }},
  ...
]
"""
    
    result = call_ollama(prompt)
    
    if result["error"] is None and result["response"]:
        try:
            insights = eval(result["response"])
            return insights
        except:
            pass
    
    # Fallback to rule-based insights
    insights = []
    
    best_days = sorted(workouts_by_day.items(), key=lambda x: x[1], reverse=True)[:2]
    if best_days:
        days = [d[0] for d in best_days]
        insights.append({
            "title": "Peak Performance Days",
            "message": f"You're strongest on {', '.join(days)}",
            "chart_data": [{"day": d[0], "intensity": d[1]} for d in best_days],
            "actionable": "Schedule heavy compounds on these days"
        })
    
    effective_exercises = sorted(exercise_totals.items(), key=lambda x: x[1], reverse=True)[:3]
    insights.append({
        "title": "Most Effective Workouts",
        "message": "Focus on these for maximum gains",
        "chart_data": [{"name": e[0].split('+')[0], "effectiveness": e[1]} for e in effective_exercises],
        "actionable": "Prioritize these exercises in future sessions"
    })
    
    # Recovery-performance correlation
    for w in recent_workouts_list[:3]:
        if hasattr(w, 'sleep_hours') and w.sleep_hours < 6:
            insights.append({
                "title": "Recovery Impact",
                "message": "Low sleep may have affected performance",
                "chart_data": [],
                "actionable": "Prioritize 7+ hours sleep before heavy sessions"
            })
            break
    
    return insights
```

**Deliverables:**
- [ ] Backend analytics aggregation queries (SQL/Python)
- [ ] iOS Charts implementation (Swift Charts)
- [ ] Insight generation logic (Python)
- [ ] Notification integration for weekly summaries
- [ ] Unit tests for metric calculations
- [ ] Dashboard UI components
- [ ] API documentation for insights endpoints

---

## 🏗️ Architecture Notes

### **AI Model Strategy (Local Ollama - ALL AI Endpoints):**
- **LLM Backend:** Local Ollama `qwen3.5:latest` via API to Django for ALL AI inference
- **All AI endpoints** call `http://localhost:11434/api/generate` (Django on localhost, or proxy for Render)
- **Django backend** orchestrates Ollama calls for:
  - Recovery analysis & recommendations
  - Nutrition planning & recipe suggestions
  - Insight generation & actionable advice
  - Future: Form feedback (Phase 2), voice coaching (Phase 3)
- **Privacy-first:** All user data stays private, no data selling
- **Model Override (Optional):** Django supports switching between models via config (`OLLM_MODEL` env var)
- **Fallback Logic:** Rule-based algorithms kick in if Ollama is unavailable (local dev, Render without Ollama)

### **On-Device Processing (iOS):**
- HealthKit data stays in Apple's ecosystem
- Local Core Data for cached workout/nutrition data
- Background fetch for data sync with backend
- Core ML for future form detection (Phase 2)

### **Cloud Processing (Django Backend):**
- Meal planning algorithms
- Analytics aggregation queries
- **Ollama API orchestration for all AI endpoints**
- User preferences stored in Django database
- Sync via HealthKit + Django REST framework

### **Ollama Connection (Django Settings):**
```python
# backend/settings.py
OLLAMA_HOST = os.getenv("OLLAMA_HOST", "http://localhost:11434")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "qwen3.5:latest")

# For Render deployment: use proxy or disable AI features
if RENDER_ENV:
    OLLAMA_HOST = None  # Use fallback rules only
```

### **Data Flow:**
```
iOS (HealthKit) → Django Backend → Ollama (Analysis) → iOS (Insights)
iOS (Manual Entry) → Django Backend → Ollama (Suggestions) → iOS
Django (Scheduled Jobs) → Generate Meal Plans → iOS (Display)
```

---

## 📱 UI/UX Requirements

### **Adaptive Interface:**
- Detect context (gym vs home vs travel)
- Adjust layout accordingly (e.g., larger buttons for workouts)
- Show relevant features based on location

### **Haptic Feedback:**
- Rest timer vibrations (countdown)
- Form correction alerts (future)
- Achievement celebrations (streaks, goals)

### **Widget Support:**
- Fitness ring alternatives (Health app widgets)
- Quick workout starter widget
- Nutrition reminders widget

### **Accessibility:**
- VoiceOver compatibility
- Large text modes
- High contrast options

---

## 🧪 Testing Requirements

**Backend (Python):**
```python
# pytest setup
pytest backend/tests/test_recovery.py
pytest backend/tests/test_nutrition.py
pytest backend/tests/test_insights.py

# Mock Ollama responses
@patch('backend.ollama.call_ollama')
def test_recovery_with_ollama(mock_ollama):
    mock_ollama.return_value = {"response": "...", "error": None}
    # Test recovery with Ollama
    pass

def test_recovery_without_ollama():
    # Test fallback logic when Ollama unavailable
    pass

# Mock HealthKit data
@patch('healthkit.HKHealthStore')
def test_recovery_algorithm(mock_health_store):
    # Test recovery score calculation
    # Test recommendation logic
    pass

# Load testing
pytest backend/tests/test_load.py
```

**iOS (Swift):**
```swift
// Xcode Unit Tests
func testMealPlanGeneration() throws {
    // Test meal plan generation
}

// XCTest UI Tests
class DashboardUITests: XCTestCase {
    func testDashboardShowsInsights() throws {
        // UI testing for dashboard
    }
}

// HealthKit Sandbox
func testHealthKitSync() throws {
    // Test HealthKit integration in sandbox
}
```

---

## 🚀 Deployment Strategy

**Phase 1 (Now - MVP+):**
- ✅ Core AI features (Recovery + Nutrition + Insights)
- ✅ HealthKit integration
- ✅ Basic iOS UI with SwiftUI
- ✅ Django backend with OpenAPI docs
- ✅ Unit tests (target 80%+ coverage)
- ✅ Ollama integration for all AI endpoints
- ✅ Fallback logic for offline/Render deployments

**Phase 2 (6 months):**
- Form feedback (Core ML pose detection)
- Voice assistant (Siri Shortcuts)
- Social accountability features

**Phase 3 (12 months):**
- Periodization engine
- Nutrition image recognition
- AR fitness mirror

---

## 📊 Success Metrics

- **Retention:** Target 30%+ daily active users
- **Engagement:** 50%+ week-over-week retention
- **Conversion:** 15-20% Pro conversion rate (if monetized)
- **Performance:** App Store rating 4.5+

---

## 🤝 Handoff Notes

**Brainstorm Input:** See `FEATURE_IDEAS.md` for original feature ideas and roadmap

**Developer Agent Responsibilities:**
- ✅ Implement backend APIs (Django REST Framework)
- ✅ Build iOS UI components (SwiftUI)
- ✅ Integrate HealthKit data
- ✅ Write unit/integration tests
- ✅ Document code and APIs (OpenAPI/Swagger)
- ✅ Set up CI/CD pipeline
- ✅ Configure Ollama connection for all AI endpoints

**Important Notes:**
1. **All AI features use local Ollama `qwen3.5:latest`** - no external cloud AI services
2. **Fallback logic is essential** for offline usage and Render deployment
3. **Ollama must be running locally** during development (`ollama serve`)
4. For Render: use environment variables to disable AI features or proxy Ollama

**Questions to Clarify:**
1. How should I handle offline-first scenarios (cache Ollama responses)?
2. What's the expected sync frequency for HealthKit data?
3. Should I include a recipe database file or generate it?
4. Do you have an Ollama proxy setup for Render deployment?

---

## 📦 Deliverable Checklist

**Required Before Code Freeze:**
- [ ] Backend API documentation (OpenAPI/Swagger)
- [ ] iOS app builds (TestFlight ready)
- [ ] HealthKit sandbox working with mocked data
- [ ] Core unit tests passing (80%+ coverage)
- [ ] Feature toggle infrastructure
- [ ] Recipe database (50+ diverse recipes)
- [ ] Ollama integration working (local dev)
- [ ] Fallback logic tested (no Ollama)

**Optional (Nice to Have):**
- [ ] Performance benchmarks
- [ ] Accessibility audit
- [ ] Internationalization basics
- [ ] Dark mode optimization

---

## 📂 Project Structure

```
ai-fitness-coach-ios/
├── FitnessDailySwiftUI/          # iOS app source
│   ├── Views/                    # SwiftUI views
│   ├── Models/                   # Data models
│   ├── Services/                 # HealthKit, API clients, Ollama
│   └── Utils/                    # Helpers
├── backend/                      # Django backend
│   ├── apps/
│   │   ├── workouts/
│   │   ├── nutrition/
│   │   ├── insights/
│   │   └── healthkit/
│   ├── tests/
│   ├── api/                      # OpenAPI specs
│   └── services/                 # Ollama client, cache
├── recipes/                      # Recipe database (JSON)
├── tests/                        # E2E tests
├── config/                       # Configuration files
└── ollama/                       # Ollama config, prompts
```

---

*Generated by Orchestrator Agent - May 2026*
*Priority: Portfolio Automation (hiring focus) | Fitness App (side project)*
*Ollama Model: qwen3.5:latest (local, privacy-first, ALL AI endpoints)*
*Last Updated: 2026-05-11*
