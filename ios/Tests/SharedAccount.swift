// Compile with DjangoAPIClient.swift only. No access to the app's credentials.
import Foundation

enum FitnessEndpoint {
    static let url = URL(string: "http://127.0.0.1:\(Int(CommandLine.arguments[1])!)/api/")
}

@main struct SharedAccount {
    static func main() async throws {
        guard let key = readLine(), !key.isEmpty else { throw URLError(.userAuthenticationRequired) }
        let client = DjangoAPIClient(token: key)
        let history = try await client.fetchWorkouts()
        let meals = try await client.fetchMeals()
        let goals = try await client.fetchGoals()
        precondition(history.count == 1 && history.first?.durationSeconds == 137)
        precondition(meals.first?.protein == 32 && goals.first?.title == "Test")
        var workout = WorkoutDTO(id: UUID(), name: "Swift session", type: "Cardio", durationMinutes: 1, caloriesBurned: 0, date: Date(), isFavorite: false)
        workout.durationSeconds = 83
        try await client.upsertWorkout(workout)
        let updated = try await client.fetchWorkouts()
        precondition(updated.count == 2 && updated.contains { $0.durationSeconds == 83 })
    }
}
