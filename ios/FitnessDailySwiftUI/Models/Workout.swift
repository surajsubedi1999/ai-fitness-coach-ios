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
    var durationSeconds: Int?
    var recordedSeconds: Double {
        healthSeconds ?? training?.elapsed ?? Double(durationSeconds ?? durationMinutes * 60)
    }
    var caloriesBurned: Int
    var date: Date
    var isFavorite: Bool
    var sessionData: Data?
    @Transient var healthSource: String?
    @Transient var healthSeconds: Double?
    @Transient var healthWatch = false
    var stamp: SessionStamp {
        SessionStamp(id: id, end: date, duration: recordedSeconds, kind: typeRaw == "Other" ? name : typeRaw, source: healthSource ?? "local")
    }
    var training: TrainingSession? {
        sessionData.flatMap { try? JSONDecoder().decode(TrainingSession.self, from: $0) }
    }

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
