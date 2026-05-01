import Foundation

enum MealType: String, CaseIterable, Codable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"
    case other = "Other"

    var id: String { rawValue }
}

struct Meal: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var type: MealType
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var date: Date
}
