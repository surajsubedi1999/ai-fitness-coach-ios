import SwiftUI
import SwiftData

@main
struct FitnessDailyApp: App {
    @AppStorage("preferredTheme") private var preferredTheme = "System"
    @StateObject private var accountSession = AccountSession.shared

    var body: some Scene {
        WindowGroup {
            AppShellView()
                .environmentObject(accountSession)
                .preferredColorScheme(FitnessTheme.colorScheme(for: preferredTheme))
        }
        .modelContainer(for: [
            Workout.self,
            Meal.self,
            FitnessGoal.self,
            DailyActivity.self
        ])
    }
}
