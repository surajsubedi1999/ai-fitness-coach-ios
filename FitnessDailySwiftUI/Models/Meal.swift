import Foundation
import SwiftData

enum MealType: String, CaseIterable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"
    case other = "Other"

    var id: String { rawValue }
}

@Model
final class Meal {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRaw: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var date: Date

    var type: MealType {
        get { MealType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    init(
        id: UUID = UUID(),
        name: String,
        type: MealType,
        calories: Int,
        protein: Double,
        carbs: Double,
        fat: Double,
        date: Date
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.date = date
    }
}
