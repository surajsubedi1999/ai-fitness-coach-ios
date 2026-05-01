import Foundation

enum WorkoutType: String, CaseIterable, Codable, Identifiable {
    case strength = "Strength"
    case cardio = "Cardio"
    case yoga = "Yoga"
    case hiit = "HIIT"
    case mobility = "Mobility"

    var id: String { rawValue }
}

struct Workout: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var type: WorkoutType
    var durationMinutes: Int
    var caloriesBurned: Int
    var date: Date
    var exercises: [Exercise]
    var isFavorite: Bool
}
