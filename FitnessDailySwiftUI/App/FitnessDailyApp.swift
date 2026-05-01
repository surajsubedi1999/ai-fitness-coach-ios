import SwiftUI
import SwiftData

@main
struct FitnessDailyApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(for: [
            Workout.self,
            Meal.self,
            FitnessGoal.self,
            DailyActivity.self
        ])
    }
}
