import Foundation

struct DailyActivity: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var steps: Int
    var activeMinutes: Int
    var caloriesBurned: Int
    var distanceKilometers: Double
}
