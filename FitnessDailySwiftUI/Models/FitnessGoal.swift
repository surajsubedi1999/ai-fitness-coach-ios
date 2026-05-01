import Foundation
import SwiftData

enum GoalType: String, CaseIterable, Identifiable {
    case fitness = "Fitness"
    case weightLoss = "Weight Loss"
    case endurance = "Endurance"
    case nutrition = "Nutrition"

    var id: String { rawValue }
}

@Model
final class FitnessGoal {
    @Attribute(.unique) var id: UUID
    var title: String
    var goalDescription: String
    var targetValue: Double
    var currentValue: Double
    var unit: String
    var typeRaw: String
    var startDate: Date
    var endDate: Date
    var isCompleted: Bool

    var type: GoalType {
        get { GoalType(rawValue: typeRaw) ?? .fitness }
        set { typeRaw = newValue.rawValue }
    }

    var progress: Double {
        guard targetValue > 0 else { return 0 }
        return min(currentValue / targetValue, 1)
    }

    init(
        id: UUID = UUID(),
        title: String,
        goalDescription: String,
        targetValue: Double,
        currentValue: Double,
        unit: String,
        type: GoalType,
        startDate: Date,
        endDate: Date,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.title = title
        self.goalDescription = goalDescription
        self.targetValue = targetValue
        self.currentValue = currentValue
        self.unit = unit
        self.typeRaw = type.rawValue
        self.startDate = startDate
        self.endDate = endDate
        self.isCompleted = isCompleted
    }
}
