import Foundation
import SwiftData

@Model
final class DailyActivity {
    @Attribute(.unique) var id: UUID
    var date: Date
    var steps: Int
    var activeMinutes: Int
    var caloriesBurned: Int
    var distanceKilometers: Double

    init(
        id: UUID = UUID(),
        date: Date,
        steps: Int,
        activeMinutes: Int,
        caloriesBurned: Int,
        distanceKilometers: Double
    ) {
        self.id = id
        self.date = date
        self.steps = steps
        self.activeMinutes = activeMinutes
        self.caloriesBurned = caloriesBurned
        self.distanceKilometers = distanceKilometers
    }
}
