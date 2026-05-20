import SwiftUI
import SwiftData

struct RootTabView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var accountSession: AccountSession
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

            CoachView()
                .tabItem {
                    Label("Coach", systemImage: "sparkles")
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
        .task(id: accountSession.isAuthenticated) {
            guard accountSession.isAuthenticated else { return }
            await startAuthenticatedDjangoSyncLoop()
        }
    }

    private func startAuthenticatedDjangoSyncLoop() async {
        await DjangoSyncService.shared.refreshAll(in: modelContext)

        let cloudIsEmpty = accountSession.counts?.totalCoreItems == 0
        seedInitialDataIfNeeded(allowForEmptyCloud: cloudIsEmpty)

        await DjangoSyncService.shared.uploadLocalSnapshot(from: modelContext)
        await accountSession.bootstrap()

        while !Task.isCancelled && accountSession.isAuthenticated {
            try? await Task.sleep(for: .seconds(12))
            await DjangoSyncService.shared.refreshAll(in: modelContext)
            try? await accountSession.fetchSyncStatus()
        }
    }

    private func seedInitialDataIfNeeded(allowForEmptyCloud: Bool) {
        guard allowForEmptyCloud else { return }
        guard workouts.isEmpty && meals.isEmpty && goals.isEmpty && dailyActivities.isEmpty else { return }

        SampleData.workouts.forEach(modelContext.insert)
        SampleData.meals.forEach(modelContext.insert)
        SampleData.goals.forEach(modelContext.insert)
        modelContext.insert(SampleData.todayActivity)

        try? modelContext.save()
    }
}
