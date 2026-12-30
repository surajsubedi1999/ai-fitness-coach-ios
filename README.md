# RepSprout

I built RepSprout for the days when the workout I planned isn't the one I can actually do. If I have ten minutes left or the equipment I wanted is taken, I want to change the rest of the session without losing the sets I've already finished.

RepSprout has two native clients. `ios/` uses SwiftUI and SwiftData, with optional HealthKit access and a Django REST API in `backend/` for account sync and coaching. `android/` uses Kotlin and Jetpack Compose. **Both are development previews**, not store releases.

## Follow a workout through the code

Start with a user who has logged two sets and suddenly has ten minutes left. The plan can change; those two sets must not.

- [Swift session model](ios/FitnessDailySwiftUI/Models/TrainingSession.swift) and [session checks](ios/Tests/SessionChecks.swift): follow pause, recovery and changes to the remaining workout.
- [Android client](android/app/src/main/): try the same flow in Kotlin and Jetpack Compose, with optional Health Connect imports.
- [Django backend](backend/): workout timing is calculated in code so a requested duration doesn’t depend on a model doing arithmetic.

[Read the engineering case study](https://surajsubedi.vercel.app/cases/ai-fitness-coach-ios)

## Try RepSprout on Android

Open `android/` in Android Studio with JDK 17 and Android SDK 36. The app runs on API 26 or newer. From `android/`, run `./gradlew :app:assembleDebug :app:testDebugUnitTest :app:lintDebug`.

On macOS, checkouts under Desktop, Documents or iCloud Drive keep generated app files in `~/Library/Caches/RepSprout/` to avoid synced duplicates like `sprout 2.xml`. After a Gradle sync, `./gradlew -q :app:properties | grep '^buildDir:'` shows the active output directory. No custom init script is required.

On first launch, choose **Use local journal** to keep workouts on this device. **Try a workout without signing in** opens a separate practice session that does not save to your journal.

From **Today**, choose **Start workout**. After a minute, finish with time only or record completed sets as you go. Use **Log workout** only for activity you finished elsewhere that isn’t already imported. Progress counts workouts, distinct active dates and workout time for today and the six preceding local dates. Backgrounding pauses the workout, not a fixed Finish by deadline.

**Already tracked this morning’s walk?** In Profile, connect Health Connect and select what to share. Today shows available daily totals, including optional average heart rate and sleep since midnight. Progress includes completed workouts from the last 30 days, with the source app. Your watch companion must first write to Health Connect. This isn't a Wear OS app and it doesn't infer reps or weights. Health Connect requires a supported Android device; workouts still work without it.

Reads refresh on foreground, every five minutes while active and on demand. Imported records and totals stay in memory, never in Django or chat. A matching workout ID or a similar session from a different source can suppress a duplicate. Matching is approximate. Disconnect to clear the view; revoke permissions in Android settings. Switching accounts clears the connection.

**Accounts:** Choose **Login** or **Register** at launch or in Profile. The Android Studio emulator in debug builds connects to `http://10.0.2.2:8000/api/`, the same local Django server as the iOS simulator. If you override `DJANGO_ALLOWED_HOSTS` locally, include `10.0.2.2` for emulator access. Physical devices and release builds require a trusted HTTPS Django root ending in `/api/`; use `-PFITNESS_API_BASE_URL=https://your-domain.example/api/` to pin it at build time. The local journal and on-device coaching also work offline. Signing in opens a separate journal. The Android client syncs completed workout summaries, meals and goals by UUID, not set notes or unfinished drafts. Chat uses the same server-side Ollama service as iOS. It needs a running model. Account deletion asks for the password and removes server data and that account’s local journal on this device.

For the optional Android integration test, point `REPSPROUT_TEST_PORT` at a disposable loopback Django **test database only** before running `:app:testDebugUnitTest --rerun-tasks`. The test creates and deletes synthetic accounts. It skips when no port is supplied.

![RepSprout in practice mode: choosing a workout, logging a set, and resting between exercises](media/repsprout.png)

*Simulator captures from a scripted practice session. No personal workout data is shown.*

## Try a workout first

Open `ios/FitnessDailySwiftUI.xcodeproj` in Xcode, choose the **FitnessDailySwiftUI** scheme and an iPhone simulator running iOS 17 or later, then press **⌘R**. The project still uses its original name; the app appears as **RepSprout**.

1. Tap **Try a workout without signing in**. Choose Strength, Home and no equipment.
2. Choose **Show my workout → View workout → Start workout**.
3. Log a set. During the break, try **Workout Rescue → Adjust remaining workout** and choose a shorter session or a quieter one.
4. Finish the workout. The summary keeps the sets from before the change.

Practice runs in memory without a server, Apple Health or an AI model. Leaving practice or quitting the app clears that session. Sign in to keep a workout history.

## What's in this version

- **Today** uses time, equipment, energy and exercise preferences to suggest a routine. The workout itself doesn't depend on a model response.
- **Finish by** adds a clock deadline before or during a workout. Pausing freezes workout time, not the deadline. RepSprout checks the earlier of the planned duration and the deadline, allowing for the current rest, a timed movement and a minute to cool down. It offers to finish with the sets already recorded. This is an in-app cue, not an alarm or an automatic completion.
- **Workout Rescue** changes the remaining plan. You can swap a movement, extend a rest, or save a session to resume later. Log reps, weight in kg or lb, or time, depending on the movement.
- **Progress** counts distinct training days. Three sessions on one day count as one day, and taking a day off doesn't erase a milestone.
- **Apple Health** can show completed workouts, including sessions recorded by Apple Watch, alongside the ones you log here. The app also reads shared steps, exercise minutes, active energy and walking/running distance. Manual entries are still useful for missing sessions and details like reps or weight.
- **Coach** uses RepSprout’s Django planner for short, quiet bodyweight circuits (5–30 whole minutes). Try “10-minute beginner workout” followed by “make it easier, no squats.” Every minute includes a work and rest interval, with a separate minute each for warming up and cooling down. Plans in chat are suggestions, not completed records. Account workout counts come from synced workout logs, not imported health records. These answers need Django but not Ollama. Open-ended chat uses local Ollama; if it fails, the question stays in history without a generated answer. Today still works without the server.

## How the data fits together

I kept two kinds of history separate. Signed-in workouts live in an account-specific SwiftData store. Django syncs workout summaries, meals and goals; set-by-set notes and unfinished workouts stay on the device. The app stores session credentials in Keychain.

HealthKit is a **read-only view**, not another upload queue. Connect it in **Profile → Apple Health** while signed in. New Health reads stay in memory and aren't uploaded to Django or sent to Coach. Disconnecting removes them from the view without deleting anything in Apple Health. It doesn't erase records previously synced by older versions.

The app looks for Health changes while open and reloads when it returns to the foreground. It uses sample IDs and compares activity category, finish time and duration to reduce duplicates across sources. This is a heuristic: two recordings may still disagree. There is no separate watchOS app or live wrist tracking. A paired Watch and iPhone are still needed to verify the complete sync path.

### Coach conversation boundaries

Edit [COACH_POLICY.md](backend/fitness/COACH_POLICY.md) to adjust the local model’s voice and scope. Restart Django after edits. [Server checks](backend/fitness/services/coach_policy.py) also screen common off-topic requests, attempts to override instructions and unsafe replies. These checks are heuristics, not a guarantee. The model gets the current message, up to two recent exchanges and active goal types, not the complete synced account. The server handles timed circuits separately.

## Run the API locally

Use Python 3.11. From the repository root:

```sh
cd backend
python3.11 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python manage.py migrate
python manage.py seed_market_data
python manage.py runserver 127.0.0.1:8000
```

The seed command loads the exercise and badge catalog. Register a test account in the simulator. Its default API address is `http://127.0.0.1:8000/api/`. Use synthetic data for development.

For optional chat, run Ollama on the backend machine. The defaults are `OLLAMA_HOST=http://localhost:11434` and `OLLAMA_MODEL=qwen3.5:latest`. The integration accepts loopback hosts only. Local inference means local to the **server**, not the iPhone. Chat uses account history and messages when enabled.

## Checks

Run these from the repository root with Xcode selected and the backend environment created above:

```sh
swiftc ios/FitnessDailySwiftUI/Models/TrainingSession.swift ios/Tests/SessionChecks.swift -o "$TMPDIR/session-checks"
"$TMPDIR/session-checks"
swiftc ios/FitnessDailySwiftUI/Services/HealthKitManager.swift ios/Tests/HealthChecks.swift -o "$TMPDIR/health-checks"
"$TMPDIR/health-checks"
backend/.venv/bin/python backend/manage.py check
backend/.venv/bin/python backend/manage.py test fitness --noinput
```

The Swift checks exercise workout state, milestones and duplicate matching. The Django tests cover authentication, account boundaries, sync identity, account deletion and coaching failure paths. These checks do not replace testing Health permissions or Watch sync on real hardware.

## Before distribution

Run `uv run --python 3.11 --no-project --with pgserver --with-requirements backend/requirements.txt python scripts/check_shared_account.py` on macOS with Swift and the Gradle dependencies cached. This migrates a disposable PostgreSQL database and runs both native API clients against the same local Django instance. It does not use a production account. New logins have separate 90-day sessions; sign out and back in to replace legacy shared tokens. Workout summaries, meals and goals sync. Practice, detailed set logs, drafts and health imports stay on the device. Test conflicting offline changes and deletions across two real devices before rollout.

Deploy one Django service with `DJANGO_SETTINGS_MODULE=config.production`, a random `DJANGO_SECRET_KEY`, explicit `DJANGO_ALLOWED_HOSTS` and one backed-up PostgreSQL database (`PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER`, `PGPASSWORD`, `PGSSLROOTCERT` for verified TLS). Only set `DJANGO_TRUST_HTTPS_PROXY=1` behind a trusted proxy that replaces forwarded protocol headers. Back up first, run `python manage.py check --deploy`, review HSTS scope, then run migrations once before enabling clients.

For signed local builds use `bash scripts/build_mobile_release.sh` on macOS. Provide the three URLs below, `DEVELOPMENT_TEAM` and installed Apple signing assets. Set `REPSPROUT_UPLOAD_STORE` to the absolute Android upload keystore path; inject `REPSPROUT_KEY_ALIAS`, `REPSPROUT_STORE_PASSWORD` and `REPSPROUT_KEY_PASSWORD` through a local secret manager. Never commit signing material. The script builds an AAB and Xcode archive without store submission.

A physical iPhone needs a signed build and a reachable HTTPS API for account features. Set `FITNESS_API_BASE_URL` to the API root ending in `/api/`. Configure `FITNESS_PRIVACY_URL` and `FITNESS_SUPPORT_URL` before distribution. `ios/Tests/ReviewConfig.py` checks the built app's Info.plist for these URLs; it does not verify the services themselves.

The local Django defaults are for development only. Before shipping, verify production configuration, account recovery, privacy disclosures, device behavior and signing. No production service or App Store download is implied by this repository.
