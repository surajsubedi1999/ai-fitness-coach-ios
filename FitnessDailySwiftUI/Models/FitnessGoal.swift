import Foundation

enum GoalType: String, CaseIterable, Codable, Identifiable {
    case fitness = "Fitness"
    case weightLoss = "Weight Loss"
    case endurance = "Endurance"
    case nutrition = "Nutrition"

    var id: String { rawValue }
}

struct FitnessGoal: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var description: String
    var targetValue: Double
    var currentValue: Double
    var unit: String
    var type: GoalType
    var startDate: Date
    var endDate: Date
    var isCompleted: Bool

    var progress: Double {
        guard targetValue > 0 else { return 0 }
        return min(currentValue / targetValue, 1)
    }
}
