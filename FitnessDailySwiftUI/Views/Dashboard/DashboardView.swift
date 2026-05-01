import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @Query(sort: \DailyActivity.date, order: .reverse) private var dailyActivities: [DailyActivity]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("FitnessDaily")
                            .font(.largeTitle.weight(.bold))
                        Text("Your activity, workouts, and nutrition in one place.")
                            .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricCard(title: "Steps", value: todayActivity.steps.formatted(), systemImage: "figure.walk")
                        MetricCard(title: "Active Minutes", value: "\(todayActivity.activeMinutes)", systemImage: "clock.fill")
                        MetricCard(title: "Calories Burned", value: "\(totalCaloriesBurned)", systemImage: "flame.fill", tint: FitnessTheme.accent)
                        MetricCard(title: "Protein", value: "\(Int(totalProtein))g", systemImage: "takeoutbag.and.cup.and.straw.fill")
                    }

                    SectionHeader(title: "Latest Workout")

                    if let workout = workouts.first {
                        WorkoutRow(workout: workout)
                    } else {
                        EmptyStateView(title: "No workouts yet", message: "Add your first workout to start tracking progress.", systemImage: "figure.run")
                    }

                    CoachPreviewCard()
                }
                .padding()
            }
            .background(FitnessTheme.background)
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
        }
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

private struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CoachPreviewCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("AI Coach Preview", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(FitnessTheme.primary)

            Text("Once Django is connected, this card will show workout plans, consistency insights, and nutrition suggestions based on your real data.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FitnessTheme.surface, in: RoundedRectangle(cornerRadius: 8))
    }
}
