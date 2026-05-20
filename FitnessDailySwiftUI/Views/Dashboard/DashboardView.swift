import SwiftUI
import SwiftData

struct DashboardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var accountSession: AccountSession
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @Query(sort: \DailyActivity.date, order: .reverse) private var dailyActivities: [DailyActivity]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    heroHeader
                    CloudSyncStatusCard()

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricCard(title: "Steps", value: todayActivity.steps.formatted(), systemImage: "figure.walk")
                        MetricCard(title: "Active Minutes", value: "\(todayActivity.activeMinutes)", systemImage: "clock.fill", tint: FitnessTheme.secondary)
                        MetricCard(title: "Calories Burned", value: "\(totalCaloriesBurned)", systemImage: "flame.fill", tint: FitnessTheme.accent)
                        MetricCard(title: "Protein", value: "\(Int(totalProtein))g", systemImage: "takeoutbag.and.cup.and.straw.fill", tint: FitnessTheme.energy)
                    }

                    SectionHeader(title: "Latest Workout")

                    if let workout = workouts.first {
                        WorkoutRow(workout: workout)
                            .padding()
                            .productCard()
                    } else {
                        EmptyStateView(title: "No workouts yet", message: "Add your first workout to start tracking progress.", systemImage: "figure.run")
                    }

                    CoachPreviewCard(isSignedIn: accountSession.isAuthenticated)
                }
                .padding()
            }
            .background(FitnessTheme.appBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("FITNESS DAILY")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FitnessTheme.primary)
                        .tracking(1.8)
                    Text("Train smarter. Recover faster.")
                        .font(.largeTitle.weight(.black))
                    Text(accountSession.isAuthenticated ? "Your progress is syncing for \(accountSession.user?.displayName ?? "your account")." : "Sign in to keep progress saved across installs.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(FitnessTheme.energy)
                    .padding(14)
                    .background(FitnessTheme.primary.opacity(0.13), in: Circle())
            }
        }
        .padding()
        .productCard()
    }

    private var todayActivity: DailyActivity {
        dailyActivities.first ?? DailyActivity(
            date: .now,
            steps: 0,
            activeMinutes: 0,
            caloriesBurned: 0,
            distanceKilometers: 0
        )
    }

    private var totalCaloriesBurned: Int {
        workouts.reduce(todayActivity.caloriesBurned) { $0 + $1.caloriesBurned }
    }

    private var totalProtein: Double {
        meals.reduce(0) { $0 + $1.protein }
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
                Text("Saved: \(counts.workouts ?? 0) workouts • \(counts.meals ?? 0) meals • \(counts.goals ?? 0) goals • \(counts.workoutPlans ?? 0) plans • \(counts.chatMessages ?? 0) coach messages")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let latest = status.latestServerUpdate {
                    Text("Last saved: \(latest)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(accountSession.isAuthenticated ? "Checking saved progress…" : "Login required before sync starts.")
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
