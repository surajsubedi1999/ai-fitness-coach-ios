import SwiftUI
import SwiftData

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var workouts: [Workout]
    @Query private var dailyActivities: [DailyActivity]

    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Today", systemImage: "house.fill")
                }

            WorkoutListView()
                .tabItem {
                    Label("Workouts", systemImage: "figure.strengthtraining.traditional")
                }

            NutritionView()
                .tabItem {
                    Label("Nutrition", systemImage: "fork.knife")
                }

            ProgressDashboardView()
                .tabItem {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(FitnessTheme.primary)
        .task {
            seedInitialDataIfNeeded()
        }
    }

    private func seedInitialDataIfNeeded() {
        guard workouts.isEmpty && dailyActivities.isEmpty else { return }

        SampleData.workouts.forEach(modelContext.insert)
        SampleData.meals.forEach(modelContext.insert)
        SampleData.goals.forEach(modelContext.insert)
        modelContext.insert(SampleData.todayActivity)

        try? modelContext.save()
    }
}
