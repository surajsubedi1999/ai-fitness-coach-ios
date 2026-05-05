import SwiftUI
import SwiftData

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var workouts: [Workout]
    @Query private var meals: [Meal]
    @Query private var goals: [FitnessGoal]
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
            await startDjangoSync()
        }
    }

    private func startDjangoSync() async {
        await DjangoSyncService.shared.refreshAll(in: modelContext)
        seedInitialDataIfNeeded()
        await DjangoSyncService.shared.uploadLocalSnapshot(from: modelContext)

        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(10))
            await DjangoSyncService.shared.refreshAll(in: modelContext)
        }
    }

    private func seedInitialDataIfNeeded() {
        guard workouts.isEmpty && meals.isEmpty && goals.isEmpty && dailyActivities.isEmpty else { return }

        SampleData.workouts.forEach(modelContext.insert)
        SampleData.meals.forEach(modelContext.insert)
        SampleData.goals.forEach(modelContext.insert)
        modelContext.insert(SampleData.todayActivity)

        try? modelContext.save()
    }
}
