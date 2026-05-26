import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var accountSession: AccountSession
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @Query(sort: \DailyActivity.date, order: .reverse) private var dailyActivities: [DailyActivity]
    @State private var isShowingAddWorkout = false
    @State private var isShowingAddMeal = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroHeader
                    quickActions

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricCard(title: "Steps", value: todayActivity.steps.formatted(), systemImage: "figure.walk")
                        MetricCard(title: "Active Minutes", value: "\(todayActivity.activeMinutes)", systemImage: "clock.fill", tint: FitnessTheme.secondary)
                        MetricCard(title: "Training Load", value: "\(weeklyTrainingMinutes)m", systemImage: "flame.fill", tint: FitnessTheme.accent)
                        MetricCard(title: "Protein Today", value: "\(Int(todayProtein))g", systemImage: "takeoutbag.and.cup.and.straw.fill", tint: FitnessTheme.energy)
                    }

                    readinessCard
                    nutritionSnapshotCard
                    latestWorkoutCard
                    CloudSyncStatusCard()
                    CoachPreviewCard(isSignedIn: accountSession.isAuthenticated)
                }
                .padding()
            }
            .background(FitnessTheme.appBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isShowingAddWorkout) {
                AddWorkoutView()
            }
            .sheet(isPresented: $isShowingAddMeal) {
                AddMealView()
            }
        }
    }

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("FITNESS DAILY")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FitnessTheme.primary)
                        .tracking(1.8)
                    Text("Today's command center")
                        .font(.largeTitle.weight(.black))
                    Text(accountSession.isAuthenticated ? "Progress is saved for \(accountSession.user?.displayName ?? "your account")." : "Sign in to keep progress saved across installs.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                ScoreBadge(score: readinessScore, title: "Readiness")
            }

            HStack(spacing: 10) {
                SummaryPill(title: "This week", value: "\(weeklyWorkouts.count) sessions", systemImage: "calendar")
                SummaryPill(title: "Food logged", value: "\(todayMeals.count) meals", systemImage: "fork.knife")
            }
        }
        .padding()
        .productCard()
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            Button {
                isShowingAddWorkout = true
            } label: {
                ActionTile(title: "Log Workout", systemImage: "plus.circle.fill", tint: FitnessTheme.primary)
            }
            .buttonStyle(.plain)

            Button {
                isShowingAddMeal = true
            } label: {
                ActionTile(title: "Log Meal", systemImage: "fork.knife.circle.fill", tint: FitnessTheme.energy)
            }
            .buttonStyle(.plain)
        }
    }

    private var readinessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Daily Focus")

            VStack(spacing: 12) {
                ProgressRow(title: "Movement", value: min(Double(todayActivity.steps) / 10_000, 1), detail: "\(todayActivity.steps.formatted()) / 10,000 steps", tint: FitnessTheme.primary)
                ProgressRow(title: "Training", value: min(Double(todayActivity.activeMinutes) / 45, 1), detail: "\(todayActivity.activeMinutes) / 45 active minutes", tint: FitnessTheme.secondary)
                ProgressRow(title: "Fuel", value: min(todayProtein / 130, 1), detail: "\(Int(todayProtein)) / 130g protein", tint: FitnessTheme.energy)
            }

            Text(focusMessage)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
        }
        .padding()
        .productCard()
    }

    private var nutritionSnapshotCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHeader(title: "Fuel Snapshot")
                Spacer()
                Text("\(todayCalories) cal")
                    .font(.headline)
            }

            HStack(spacing: 12) {
                MacroTile(title: "Protein", value: "\(Int(todayProtein))g", color: FitnessTheme.energy)
                MacroTile(title: "Carbs", value: "\(Int(todayCarbs))g", color: FitnessTheme.secondary)
                MacroTile(title: "Fat", value: "\(Int(todayFat))g", color: FitnessTheme.accent)
            }
        }
        .padding()
        .productCard()
    }

    private var latestWorkoutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Latest Workout")

            if let workout = workouts.first {
                WorkoutRow(workout: workout)
            } else {
                EmptyStateView(title: "No workouts yet", message: "Add your first workout to start tracking progress.", systemImage: "figure.run")
            }
        }
        .padding()
        .productCard()
    }

    private var todayActivity: DailyActivity {
        dailyActivities.first { Calendar.current.isDateInToday($0.date) } ?? DailyActivity(
            date: .now,
            steps: 0,
            activeMinutes: 0,
            caloriesBurned: 0,
            distanceKilometers: 0
        )
    }

    private var todayMeals: [Meal] {
        meals.filter { Calendar.current.isDateInToday($0.date) }
    }

    private var weeklyWorkouts: [Workout] {
        workouts.filter { $0.date >= weekStart }
    }

    private var weekStart: Date {
        Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
    }

    private var weeklyTrainingMinutes: Int {
        weeklyWorkouts.reduce(0) { $0 + $1.durationMinutes }
    }

    private var todayCalories: Int {
        todayMeals.reduce(0) { $0 + $1.calories }
    }

    private var todayProtein: Double {
        todayMeals.reduce(0) { $0 + $1.protein }
    }

    private var todayCarbs: Double {
        todayMeals.reduce(0) { $0 + $1.carbs }
    }

    private var todayFat: Double {
        todayMeals.reduce(0) { $0 + $1.fat }
    }

    private var readinessScore: Int {
        let movement = min(Double(todayActivity.steps) / 10_000, 1) * 35
        let training = min(Double(todayActivity.activeMinutes) / 45, 1) * 30
        let fuel = min(todayProtein / 130, 1) * 25
        let consistency = min(Double(weeklyWorkouts.count) / 4, 1) * 10
        return Int((movement + training + fuel + consistency).rounded())
    }

    private var focusMessage: String {
        if todayActivity.steps < 5_000 {
            return "Build the day around movement first: a walk, a short lift, or a mobility block."
        }

        if todayProtein < 80 {
            return "Protein is the easiest upgrade right now. Add one high-protein meal before the day ends."
        }

        if weeklyWorkouts.count < 3 {
            return "You have room for another session this week. Keep it simple and logged."
        }

        return "Strong day. Keep recovery steady and protect tomorrow's session."
    }
}

private struct CloudSyncStatusCard: View {
    @EnvironmentObject private var accountSession: AccountSession

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Account Sync", systemImage: "checkmark.icloud.fill")
                    .font(.headline)
                    .foregroundStyle(FitnessTheme.primary)
                Spacer()
                if accountSession.isAuthenticated {
                    Text("CONNECTED")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(FitnessTheme.energy)
                }
            }

            if let status = accountSession.syncStatus {
                let counts = status.counts
                Text("Saved: \(counts.workouts ?? 0) workouts, \(counts.meals ?? 0) meals, \(counts.goals ?? 0) goals, \(counts.workoutPlans ?? 0) plans, \(counts.chatMessages ?? 0) coach messages")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let latest = status.latestServerUpdate {
                    Text("Last saved: \(latest)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(accountSession.isAuthenticated ? "Checking saved progress..." : "Login required before sync starts.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .productCard()
    }
}

private struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(.secondary)
            .tracking(1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CoachPreviewCard: View {
    let isSignedIn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Coach Status", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(FitnessTheme.primary)

            Text(isSignedIn ? "Workout plans, challenges, badges, and coach chat are connected to your account." : "Sign in to connect your coach to your saved fitness history.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .productCard()
    }
}

private struct ScoreBadge: View {
    let score: Int
    let title: String

    var body: some View {
        VStack(spacing: 2) {
            Text("\(score)")
                .font(.title.weight(.black))
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .frame(width: 84, height: 84)
        .background(FitnessTheme.primary.opacity(0.13), in: Circle())
        .overlay {
            Circle()
                .stroke(FitnessTheme.primary.opacity(0.55), lineWidth: 2)
        }
    }
}

private struct SummaryPill: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(FitnessTheme.primary)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.bold))
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(FitnessTheme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct ActionTile: View {
    let title: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
            Text(title)
                .font(.headline)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .productCard()
    }
}

private struct ProgressRow: View {
    let title: String
    let value: Double
    let detail: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: value, total: 1)
                .tint(tint)
        }
    }
}

private struct MacroTile: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 4)
                .fill(color)
                .frame(width: 28, height: 4)
            Text(value)
                .font(.title3.weight(.bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
