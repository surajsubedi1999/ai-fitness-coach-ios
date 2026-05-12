# Developer Mega Prompt: AI Fitness App - Phase 2 Advanced Features

## 📋 Project Context

**Repository:** `/Users/suraj/Desktop/AI_Fitness/ai-fitness-coach-ios/`
**iOS App:** `FitnessDailySwiftUI/`
**Backend:** `backend/` (Django)
**API Root:** `http://127.0.0.1:8000/api/`

---

## 🎯 Current Status: Phase 1 Complete

✅ **Completed Features (Phase 1):**
- Smart Recovery Assistant (Ollama-based)
- AI Nutrition Coach (meal planning, recipe suggestions)
- Fitness Insights Dashboard (analytics, trends)
- HealthKit integration (sleep, HRV, workouts)
- Basic CRUD workout management
- OpenAPI documentation
- Unit tests (80%+ coverage)

---

## 🚀 Phase 2 Goals: Advanced Workout Features

**Focus:** Transform from basic CRUD app to a feature-rich, engaging fitness companion.

**Key Objectives:**
1. **AI Workout Generator** - Dynamic, personalized workout plans
2. **Form Feedback System** - Pose detection + real-time corrections
3. **Voice-First Coaching** - Hands-free Siri integration
4. **Social Accountability** - Challenges, friends, leaderboards
5. **Rich Workout Library** - Video demos, progressions, regressions
6. **Gamification** - Streaks, badges, achievements
7. **Periodization Engine** - Auto-generate training cycles

---

## 🔧 Implementation Plan

### **Feature 1: AI Workout Generator** 💪

**Purpose:** Generate personalized workouts based on user profile, equipment, goals, and energy level.

**Backend (Django):**
```python
# Models
class WorkoutPlan(models.Model):
    # user, name, description, exercises (JSON/related), sets, reps, rest, difficulty, 
    # equipment_required, duration_estimate, tags, created_at

class ExerciseLibrary(models.Model):
    # name, category (strength/cardio/mobility), instructions, video_url, 
    # progressions, regressions, equipment, muscles_targeted, rpe_scale, 
    # modifications, created_at

class WorkoutSession(models.Model):
    # user, workout_plan (FK), exercises_completed, actual_sets, reps, notes, 
    # date_completed, duration, rating

# API Endpoints
GET  /api/workouts/generate/         # Generate personalized workout
POST /api/workouts/generate/         # Generate with parameters
GET  /api/workouts/library/          # Browse exercise library
GET  /api/workouts/{id}/             # Get specific workout
POST /api/workouts/{id}/complete/    # Mark workout as complete
GET  /api/workouts/history/          # View workout history
```

**Workout Generation Logic (Ollama):**
```python
def generate_workout(user: User, params: dict) -> dict:
    """
    Generate personalized workout using Ollama.
    """
    prompt = f"""Generate a workout for:
- User goal: {user.goal}
- Fitness level: {user.fitness_level}
- Available equipment: {params.get('equipment', user.available_equipment) or 'bodyweight'}
- Location: {params.get('location', 'home') or 'home'}
- Time available: {params.get('duration', 45)} minutes
- Energy level: {params.get('energy', 'medium')}
- Injury concerns: {params.get('injuries', []) or user.injuries}
- Skip exercises for: {params.get('avoid', []) or []}
- Focus areas: {params.get('focus', []) or user.focus_areas}

Generate workout in JSON:
{{
  "name": "<workout name>",
  "difficulty": "<beginner/intermediate/advanced>",
  "duration": <minutes>,
  "exercises": [
    {{
      "exercise": "<exercise name>",
      "sets": <number>,
      "reps_range": "<range or 'AMRAP'>",
      "rest_seconds": <number>,
      "instructions": "<brief>",
      "video_url": "<url or null>"
    }},
    ...
  ],
  "warmup": [...],
  "cooldown": [...]
}}
"""
    
    result = call_ollama(prompt)
    
    if result["error"] is None and result["response"]:
        try:
            workout = eval(result["response"])
            return workout
        except:
            pass
    
    # Fallback: use predefined templates
    return get_template_workout(user.goal, params)
```

**Workout Template System:**
```python
WORKOUT_TEMPLATES = {
    "upper_body_strength": {
        "name": "Upper Body Strength",
        "exercises": ["Push-ups", "Pull-ups", "Dips", "Shoulder Press"],
        "difficulty": "intermediate",
        "duration": 45
    },
    "lower_body_hypertrophy": {
        "name": "Lower Body Growth",
        "exercises": ["Squats", "Lunges", "Leg Press", "Calf Raises"],
        "difficulty": "intermediate",
        "duration": 50
    },
    # ... 20+ more templates
}

def get_template_workout(goal: str, params: dict) -> dict:
    """Get workout from templates based on user profile."""
    template_key = f"{goal.lower()}_{params.get('equipment', 'bodyweight')}"
    template = WORKOUT_TEMPLATES.get(template_key, WORKOUT_TEMPLATES["general"])
    return {
        "name": template["name"],
        "exercises": template["exercises"],
        "duration": template["duration"]
    }
```

**Deliverables:**
- [ ] Exercise library (50+ exercises with videos)
- [ ] Workout template system (20+ templates)
- [ ] Ollama-based generation logic
- [ ] API endpoints
- [ ] iOS workout display UI
- [ ] Unit tests

---

### **Feature 2: Form Feedback System** 📹

**Purpose:** Use Core ML pose detection to provide real-time form corrections.

**iOS Integration (SwiftUI + Core ML):**
```swift
import Vision
import AVFoundation

class FormFeedbackManager {
    private var detector: VNDetector?
    private var poseModel: VNCoreMLModel?
    
    func initialize() {
        // Load Core ML pose detection model
        guard let modelURL = Bundle.main.url(forResource: "pose_detection", withExtension: "mlmodelc"),
              let model = try? VNCoreMLModel(for: VNImportedMLModel(contentsOf: modelURL)) {
            poseModel = model
        }
        
        // Setup camera
        cameraStream = AVCaptureDevice.default(.builtInWideAngleCamera, mode: .continuous)
        videoPreviewLayer = AVCaptureVideoPreviewLayer(session: session)
    }
    
    func detectPose() -> Pose? {
        guard let poseModel = poseModel else { return nil }
        
        let request = VNRequest(for: poseModel)
        // ... process frames
    }
}

struct FormFeedbackView: View {
    let detectedPose: Pose?
    let currentExercise: Exercise?
    
    var body: some View {
        VStack {
            // Camera preview
            videoPreviewLayer
    
            // Form score
            FormScoreView(score: detectedPose?.quality.score, pose: detectedPose)
    
            // Corrections
            ForEach(corrections) { correction in
                CorrectionAlertView(alert: correction)
            }
        }
    }
}

struct FormScoreView: View {
    let score: Double?
    
    var body: some View {
        VStack {
            Text("Form Quality")
                .font(.largeTitle)
            
            CircularProgressView(value: score ?? 0, target: 100)
            
            if let score = score, score < 70 {
                Text("Improve your form")
                    .foregroundColor(.red)
            } else if score! >= 90 {
                Text("Excellent form!")
                    .foregroundColor(.green)
            }
        }
    }
}
```

**Form Feedback Logic (Python/Backend):**
```python
class FormAnalyzer:
    def analyze_form(self, pose_data: dict, exercise: Exercise) -> dict:
        """
        Analyze form and provide corrections.
        """
        issues = []
        
        if exercise.name == "squat":
            knee_angle = pose_data.get("knee_angle", 180)
            hip_angle = pose_data.get("hip_angle", 0)
            
            if knee_angle < 150:  # Knees not tracking
                issues.append({
                    "type": "knee_tracking",
                    "message": "Keep knees aligned with toes",
                    "severity": "medium"
                })
            
            if abs(hip_angle - 90) > 10:  # Depth issue
                issues.append({
                    "type": "squat_depth",
                    "message": "Go deeper while maintaining torso angle",
                    "severity": "low"
                })
        
        return {
            "score": calculate_score(issues),
            "corrections": issues
        }
```

**Core ML Model Setup:**
```python
# backend/services/form_feedback.py
import coremltools as ct
from vision_models import PoseDetectionModel

class FormFeedbackService:
    def __init__(self):
        self.pose_model = PoseDetectionModel()
        self.exercise_models = {}
    
    def load_models(self):
        """Load Core ML models"""
        self.pose_model.load("pose_detection_v1.mlmodelc")
        for exercise, model_path in EXERCISE_MODELS.items():
            self.exercise_models[exercise] = ct.models.MLModel(model_path)
    
    def analyze_frame(self, frame: np.array, exercise: str) -> dict:
        """Analyze single frame for form"""
        # ... pose detection
        pass
```

**Deliverables:**
- [ ] Core ML pose detection model (trained or Apple's Vision framework)
- [ ] Form analysis algorithms per exercise
- [ ] iOS camera integration
- [ ] Real-time feedback UI
- [ ] Backend form validation APIs
- [ ] Video demonstrations of good/poor form

---

### **Feature 3: Voice-First Fitness** 🎤

**Purpose:** Hands-free coaching via Siri Shortcuts and in-app voice commands.

**iOS Integration:**
```swift
import AVFoundation

class VoiceCoachingManager {
    private var speechRecognizer = AVSpeechRecognizer()
    private var synthesizer = AVSpeechSynthesizer()
    
    func setupSiriShortcut() {
        // Create Siri Intent
        let intent = WorkoutIntent()
        let handler = INInteraction(intent: intent, resolution: nil) { [weak self] response, error in
            self?.handleWorkoutIntent(response)
        }
        handler.activate()
    }
    
    func setupInAppVoice() {
        // Enable in-app voice commands
        speechRecognizer.delegate = self
        synthesizer.delegate = self
        
        // Configure for fitness context
        speechRecognizer.preferredSpeechLanguages = ["en-US"]
        synthesizer.voice = AVSpeechSynthesize.speechVoiceWithVoiceID("com.apple.speech.synthesis.voice.Alex")
    }
    
    func announceWorkout("What should I do today?") -> Workout?
    func announceMidWorkoutCheck() -> Bool
    func announceCompletionSummary() -> String
}

struct VoiceCommandView: View {
    @State private var isListening = false
    
    var body: some View {
        VStack {
            // Microphone button
            MicrophoneButton(isActive: isListening, onToggle: toggleListening)
            
            // Listening indicator
            if isListening {
                ListeningIndicatorView()
            }
            
            // Last spoken command
            Text(lastCommand)
                .font(.subheadline)
                .padding()
        }
    }
}
```

**Siri Intent Definition (JSON):**
```json
{
  "name": "FitStart",
  "description": "Start a workout",
  "handlers": {
    "parameters": {
      "types": {
        "type1": "string",
        "type2": "string"
      }
    }
  }
}
```

**Voice Command Logic (Python):**
```python
from langchain_core.prompts import ChatPromptTemplate
from langchain_ollama import ChatOllama

class VoiceCoach:
    def __init__(self):
        self.llm = ChatOllama(model="qwen3.5:latest")
    
    async def handle_command(self, text: str, user: User) -> dict:
        """Process voice command"""
        
        prompt = ChatPromptTemplate.from_messages([
            ("system", "You are a fitness coach. Respond concisely."),
            ("human", "{text}"),
        ])
        
        chain = prompt | self.llm
        
        response = await chain.invoke({
            "text": text,
            "goal": user.goal,
            "fitness_level": user.fitness_level,
            "injuries": user.injuries,
        })
        
        return {
            "command": text,
            "response": response["response"],
            "action": self.determine_action(response["response"])
        }
    
    def determine_action(self, response: str) -> str:
        """Determine action from response"""
        if "workout" in response.lower():
            return "start_workout"
        elif "form" in response.lower():
            return "request_form_check"
        elif "stop" in response.lower():
            return "stop_workout"
        else:
            return "acknowledge"
```

**Siri Shortcut Workflows:**
- "Quick Workout" - One-tap workout start
- "Log Meal" - Automatic meal logging
- "Show Progress" - Weekly summary
- "Form Check" - Mid-workout form reminder
- "Motivation Boost" - Inspirational quote

**Deliverables:**
- [ ] Siri intent definitions
- [ ] In-app voice recognition
- [ ] Voice command handlers
- [ ] TTS for announcements
- [ ] Accessibility (VoiceOver) support

---

### **Feature 4: Social Accountability** 👥

**Purpose:** Build community features for motivation and consistency.

**Backend (Django):**
```python
# Models
class Friend(models.Model):
    # user (FK), friend (FK - other User), joined_at

class Challenge(models.Model):
    # name, description, goal_type, target_value, start_date, end_date, 
    # participants, status (active/completed), created_at

class ActivityLog(models.Model):
    # user, action, details, created_at

class Leaderboard(models.Model):
    # challenge (FK), users (JSON), ranking, created_at

# API Endpoints
GET  /api/friends/                    # Get friends list
POST /api/friends/                   # Add friend
DELETE /api/friends/{id}/            # Remove friend
GET  /api/challenges/                # Browse challenges
POST /api/challenges/{id}/join/     # Join challenge
GET  /api/challenges/{id}/           # Get challenge details
GET  /api/challenges/{id}/activity/  # Challenge progress
GET  /api/leaderboard/               # Get rankings
POST /api/achievements/             # Claim achievement
```

**Challenge Logic:**
```python
class ChallengeManager:
    def create_challenge(self, params: dict) -> Challenge:
        """Create weekly challenge"""
        return Challenge.objects.create(
            name=params["name"],
            goal_type=params["type"],
            target_value=params["target"],
            start_date=timezone.now(),
            end_date=timezone.now() + timedelta(weeks=1)
        )
    
    def update_progress(self, user: User, progress: float) -> dict:
        """Update user progress in challenge"""
        challenge = Challenge.objects.get(pk=progress["challenge_id"])
        user_progress = challenge.participants.get(user=user)
        
        user_progress.progress = progress["value"]
        user_progress.save()
        
        # Check for achievements
        achievements = self.check_achievements(challenge, user, progress)
        
        return {
            "progress": user_progress.progress,
            "achievements_earned": achievements
        }
    
    def check_achievements(self, challenge: Challenge, user: User, progress: dict) -> list:
        """Check for milestone achievements"""
        achievements = []
        
        if progress["value"] >= challenge.target_value * 0.5:
            achievements.append("Halfway there")
        if progress["value"] >= challenge.target_value * 0.75:
            achievements.append("Almost there!")
        if progress["value"] >= challenge.target_value:
            achievements.append("Challenge completed!")
        
        return achievements
```

**Social UI (SwiftUI):**
```swift
struct ChallengeList: View {
    let challenges: [Challenge]
    
    var body: some View {
        List {
            ForEach(challenges) { challenge in
                ChallengeRowView(challenge: challenge, onTap: joinChallenge)
            }
        }
    }
}

struct FriendsView: View {
    let friends: [User]
    
    var body: some View {
        TabView {
            // Friends list
            FriendsListView(friends: friends)
            
            // Chat with friends
            FriendsChatView(friends: friends)
            
            // Shared achievements
            AchievementsView(friends: friends)
        }
    }
}
```

**Deliverables:**
- [ ] Friend system (CRUD)
- [ ] Challenge system (create, join, complete)
- [ ] Leaderboard rankings
- [ ] Achievement/badge system
- [ ] Push notifications for friend activity
- [ ] Chat/messaging system (optional Phase 3)

---

### **Feature 5: Rich Workout Library** 📚

**Purpose:** Provide video demos, progressions, and regressions for every exercise.

**Content Management:**
```python
# backend/content/
├── exercises/
│   ├── squat/
│   │   ├── exercise.md
│   │   ├── good_form.mp4
│   │   ├── poor_form.mp4
│   │   ├── progression.mp4
│   │   ├── regression.mp4
│   │   └── instructions.md
│   └── ...
└── workout_videos/
    ├── upper_body.mp4
    └── ...
```

**Exercise Detail Model:**
```python
class ExerciseDetail(models.Model):
    name = models.CharField(max_length=200)
    category = models.CharField(max_length=50)  # strength, cardio, mobility
    
    # Media
    video_url = models.URLField(blank=True)
    image = models.ImageField(upload_to='exercises/')
    
    # Instructions
    instructions = models.TextField()
    muscle_groups = models.JSONField()
    
    # Variations
    progressions = models.JSONField()  # Harder variations
    regressions = models.JSONField()   # Easier variations
    
    # Form tips
    common_mistakes = models.JSONField()
    form_tips = models.JSONField()
    
    # Equipment
    equipment_required = models.CharField(max_length=200)
    equipment_alternatives = models.JSONField()
    
    # Tags
    tags = models.JSONField()  # ["beginner", "strength", "legs"]
```

**Deliverables:**
- [ ] Exercise library (50+ exercises)
- [ ] Video hosting (or embed from YouTube/Vimeo)
- [ ] Exercise detail pages
- [ ] Search/filter functionality
- [ ] Bookmark/saved exercises
- [ ] User ratings/reviews

---

### **Feature 6: Gamification System** 🏆

**Purpose:** Drive engagement with streaks, badges, and achievements.

**Backend:**
```python
# Models
class Streak(models.Model):
    # user, activity_type, started_at, ended_at (null if active)

class Badge(models.Model):
    # name, description, icon, rarity, criteria (JSON), created_at

class BadgeUser(models.Model):
    # user, badge (FK), earned_at

class Achievement(models.Model):
    # user, type, details, earned_at

# API Endpoints
GET  /api/streaks/                   # Get active streaks
GET  /api/badges/                    # List available badges
GET  /api/badges/owned/              # List earned badges
POST /api/achievements/             # Claim achievement
```

**Gamification Logic:**
```python
class GamificationEngine:
    def update_streaks(self, date: date) -> dict:
        """Update all streaks"""
        streaks_to_reset = []
        streaks_to_extend = []
        
        for user in User.objects.all():
            # Check workout streak
            last_workout = user.workouts.filter(date=timezone.now().date()).latest('created_at')
            streak_count = (timezone.now().date() - last_workout.date()).days
            
            if streak_count == 1:
                streaks_to_extend.append(user)
            elif streak_count > 1:
                streaks_to_reset.append(user)
        
        # Award badges
        badges_to_earn = self.check_badge_criteria(streaks_to_extend)
        
        return {
            "streaks_extended": streaks_to_extend,
            "badges_earned": badges_to_earn
        }
    
    def check_badge_criteria(self, users: list[User], criteria: dict) -> list:
        """Check which users qualify for badges"""
        earned = []
        
        for user, badge_name in criteria.items():
            badge = Badge.objects.get(name=badge_name)
            user_badges = BadgeUser.objects.filter(user=user)
            
            if user_badges.count() < badge.requirements:
                user_badges.create(badge=badge)
                earned.append(badge_name)
        
        return earned
```

**iOS Gamification UI:**
```swift
struct GamificationView: View {
    let streaks: [Streak]
    let badges: [Badge]
    let achievements: [Achievement]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Streaks
                StreaksView(streaks: streaks)
                
                // Badges
                BadgesView(badges: badges)
                
                // Achievements
                AchievementsView(achievements: achievements)
            }
        }
    }
}

struct StreaksView: View {
    let streaks: [Streak]
    
    var body: some View {
        VStack {
            ForEach(streaks) { streak in
                StreakCardView(streak: streak, onTap: extendStreak)
            }
        }
    }
}
```

**Deliverables:**
- [ ] Streak tracking system
- [ ] Badge/achievement system
- [ ] Gamification UI
- [ ] Push notifications for streaks
- [ ] Leaderboard UI

---

## 🏗️ Architecture Updates

### **Phase 2 Additions:**

**New Django Apps:**
```
backend/apps/
├── workouts/          # Workout generation, sessions
├── exercises/         # Exercise library
├── social/            # Friends, challenges, leaderboards
├── gamification/      # Streaks, badges, achievements
├── voice/             # Voice coaching
├── form_feedback/     # Pose detection analysis
└── healthkit/         # HealthKit integration (Phase 1)
```

**New iOS Frameworks:**
```
FitnessDailySwiftUI/
├── Services/
│   ├── WorkoutGenerator/
│   ├── FormFeedback/
│   ├── VoiceCoaching/
│   ├── SocialManager/
│   └── Gamification/
└── Views/
    ├── WorkoutLibrary/
    ├── Challenges/
    ├── Friends/
    ├── Achievements/
    └── VoiceCommands/
```

### **Ollama Integration:**
- **Workout generation:** Ollama prompts for personalized plans
- **Form analysis:** Rule-based (Core ML) + Ollama explanations
- **Voice coaching:** Ollama for natural conversation
- **Chat assistant:** Ollama for Q&A

### **Core ML Models:**
- Pose detection model (Apple Vision or custom)
- Exercise-specific models (future)
- Face recognition (optional, privacy-conscious)

---

## 🧪 Testing Strategy

**Backend Tests:**
```python
# Workout generation tests
def test_workout_generation():
    user = User.objects.create(...)
    workout = generate_workout(user, params)
    assert len(workout["exercises"]) > 0

# Form feedback tests
def test_form_analysis():
    pose_data = mock_pose_data()
    exercise = Exercise.objects.get(name="squat")
    analysis = analyzer.analyze_form(pose_data, exercise)
    assert 0 <= analysis["score"] <= 100

# Social tests
def test_challenge_creation():
    challenge = ChallengeManager().create_challenge(params)
    assert challenge.status == "active"

def test_progress_tracking():
    progress = ChallengeManager().update_progress(user, progress)
    assert progress["progress"] > 0
```

**iOS Tests:**
```swift
// Workout generator tests
func testWorkoutGeneration() throws {
    // Test workout generation with different params
}

// Voice command tests
func testVoiceRecognition() async throws {
    // Test Siri intent handling
}

// Form feedback tests
func testPoseDetection() async throws {
    // Test Core ML model accuracy
}
```

---

## 🚀 Deployment Strategy

**Phase 2 Deliverables (6 months):**
- ✅ Advanced workout generation
- ✅ Form feedback MVP
- ✅ Voice coaching beta
- ✅ Social features
- ✅ Rich workout library
- ✅ Gamification system
- ✅ Periodization engine basics
- ✅ Enhanced UI/UX

**Phase 3 Prep:**
- ✅ Codebase cleanup
- ✅ Performance optimization
- ✅ Security audit
- ✅ Documentation
- ✅ Beta testing

**Phase 3 (Final Launch):**
- ✅ Production deployment
- ✅ App Store submission
- ✅ Performance monitoring
- ✅ Analytics setup
- ✅ Monetization integration

---

## 📊 Success Metrics

**Phase 2 KPIs:**
- **Workout completion rate:** Target 40%+
- **Form feedback usage:** Target 60%+
- **Voice command adoption:** Target 30%+
- **Social engagement:** Target 20%+
- **Streak maintenance:** Target 25%+
- **App Store rating:** Target 4.5+

---

## 🤝 Handoff Notes

**What Was Done (Phase 1):**
- ✅ Basic CRUD workout management
- ✅ Smart Recovery Assistant
- ✅ AI Nutrition Coach
- ✅ Fitness Insights Dashboard
- ✅ HealthKit integration
- ✅ OpenAPI docs
- ✅ Unit tests

**What's Next (Phase 2):**
- 🔄 Advanced workout features
- 🔄 Form feedback system
- 🔄 Voice coaching
- 🔄 Social accountability
- 🔄 Rich content library
- 🔄 Gamification
- 🔄 Periodization basics

**Questions:**
1. Do you have Core ML pose models, or should I train/use Apple's Vision?
2. How should I handle video hosting (self-hosted, YouTube, Vimeo)?
3. What's the privacy policy for social features?
4. Should I implement Firebase Analytics or use local-only stats?

---

*Generated by Orchestrator Agent - May 2026*
*Priority: Portfolio Automation (hiring focus) | Fitness App (side project)*
*Ollama Model: qwen3.5:latest (local, privacy-first)*
*Phase 2: Advanced Workout Features*
