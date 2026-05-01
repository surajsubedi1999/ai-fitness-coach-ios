import Foundation
import SwiftData

enum WorkoutType: String, CaseIterable, Identifiable {
    case strength = "Strength"
    case cardio = "Cardio"
    case yoga = "Yoga"
    case hiit = "HIIT"
    case mobility = "Mobility"

    var id: String { rawValue }
}

@Model
final class Workout {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRaw: String
    var durationMinutes: Int
    var caloriesBurned: Int
    var date: Date
    var isFavorite: Bool

    var type: WorkoutType {
        get { WorkoutType(rawValue: typeRaw) ?? .strength }
        set { typeRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        type: WorkoutType,
        durationMinutes: Int,
        caloriesBurned: Int,
        date: Date,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.durationMinutes = durationMinutes
        self.caloriesBurned = caloriesBurned
        self.date = date
        self.isFavorite = isFavorite
    }
}
