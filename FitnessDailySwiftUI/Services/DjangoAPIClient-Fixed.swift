import Foundation

struct PaginatedResponse<Value: Decodable>: Decodable {
    let count: Int
    let next: String?
    let previous: String?
    let results: [Value]
}

struct WorkoutDTO: Codable, Identifiable {
    var id: UUID
    var name: String
    var type: String
    var durationMinutes: Int
    var caloriesBurned: Int
    var date: Date
    var isFavorite: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, type, durationMinutes, caloriesBurned, date, isFavorite
        case duration_minutes = "duration_minutes"
        case calories_burned = "calories_burned"
    }

    init(id: UUID, name: String, type: String, durationMinutes: Int, caloriesBurned: Int, date: Date, isFavorite: Bool) {
        self.id = id
        self.name = name
        self.type = type
        self.durationMinutes = durationMinutes
        self.caloriesBurned = caloriesBurned
        self.date = date
        self.isFavorite = isFavorite
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: name)
        type = try container.decode(String.self, forKey: type)
        durationMinutes = try container.decode(Int.self, forKey: durationMinutes)
        caloriesBurned = try container.decode(Int.self, forKey: caloriesBurned)
        date = try container.decode(Date.self, forKey: date)
        isFavorite = try container.decode(Bool.self, forKey: isFavorite)
    }
}

struct MealDTO: Codable, Identifiable {
    var id: UUID
    var name: String
    var type: String
    var calories: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var date: Date

    enum CodingKeys: String, CodingKey {
        case id, name, type, calories, protein, carbs, fat, date
        case calories = "calories"
        case protein = "protein"
        case carbs = "carbs"
        case fat = "fat"
    }

    init(id: UUID, name: String, type: String, calories: Int, protein: Double, carbs: Double, fat: Double, date: Date) {
        self.id = id
        self.name = name
        self.type = type
        self.calories = calories
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.date = date
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: name)
        type = try container.decode(String.self, forKey: type)
        calories = try container.decode(Int.self, forKey: calories)
        protein = try container.decodeFlexibleDouble(forKey: protein)
        carbs = try container.decodeFlexibleDouble(forKey: carbs)
        fat = try container.decodeFlexibleDouble(forKey: fat)
        date = try container.decode(Date.self, forKey: date)
    }
}

struct FitnessGoalDTO: Codable, Identifiable {
    var id: UUID
    var title: String
    var goalDescription: String
    var targetValue: Double
    var currentValue: Double
    var unit: String
    var type: String
    var startDate: Date
    var endDate: Date
    var isCompleted: Bool

    enum CodingKeys: String, CodingKey {
        case id, title, goalDescription, targetValue, currentValue, unit, type, startDate, endDate, isCompleted
        case targetValue = "target_value"
        case currentValue = "current_value"
        case startDate = "start_date"
        case endDate = "end_date"
    }

    init(
        id: UUID,
        title: String,
        goalDescription: String,
        targetValue: Double,
        currentValue: Double,
        unit: String,
        type: String,
        startDate: Date,
        endDate: Date,
        isCompleted: Bool
    ) {
        self.id = id
        self.title = title
        self.goalDescription = goalDescription
        self.targetValue = targetValue
        self.currentValue = currentValue
        self.unit = unit
        self.type = type
        self.startDate = startDate
        self.endDate = endDate
        self.isCompleted = isCompleted
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: title)
        goalDescription = try container.decode(String.self, forKey: goalDescription)
        targetValue = try container.decodeFlexibleDouble(forKey: targetValue)
        currentValue = try container.decodeFlexibleDouble(forKey: currentValue)
        unit = try container.decode(String.self, forKey: unit)
        type = try container.decode(String.self, forKey: type)
        startDate = try container.decode(Date.self, forKey: startDate)
        endDate = try container.decode(Date.self, forKey: endDate)
        isCompleted = try container.decode(Bool.self, forKey: isCompleted)
    }
}

struct DailyActivityDTO: Codable, Identifiable {
    var id: UUID
    var date: Date
    var steps: Int
    var activeMinutes: Int
    var caloriesBurned: Int
    var distanceKilometers: Double

    enum CodingKeys: String, CodingKey {
        case id, date, steps, activeMinutes, caloriesBurned, distanceKilometers
    }

    init(id: UUID, date: Date, steps: Int, activeMinutes: Int, caloriesBurned: Int, distanceKilometers: Double) {
        self.id = id
        self.date = date
        self.steps = steps
        self.activeMinutes = activeMinutes
        self.caloriesBurned = caloriesBurned
        self.distanceKilometers = distanceKilometers
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        steps = try container.decode(Int.self, forKey: .steps)
        activeMinutes = try container.decode(Int.self, forKey: .activeMinutes)
        caloriesBurned = try container.decode(Int.self, forKey: .caloriesBurned)
        distanceKilometers = try container.decodeFlexibleDouble(forKey: .distanceKilometers)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(date, forKey: .date)
        try container.encode(steps, forKey: .steps)
        try container.encode(activeMinutes, forKey: .activeMinutes)
        try container.encode(caloriesBurned, forKey: .caloriesBurned)
        try container.encode(distanceKilometers, forKey: .distanceKilometers)
    }
}

enum DjangoAPIError: LocalizedError {
    case invalidResponse
    case requestFailed(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "The Django API returned an invalid response."
        case .requestFailed(let statusCode, let body):
            "Django API request failed with HTTP \(statusCode): \(body)"
        }
    }
}

final class DjangoAPIClient {
    static let shared = DjangoAPIClient()

    var baseURL = URL(string: "http://127.0.0.1:8000/api/")!

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder.fitnessDailyDecoder
        self.encoder = JSONEncoder.fitnessDailyEncoder
    }

    func fetchWorkouts() async throws -> [WorkoutDTO] {
        try await fetchPaginated("workouts/")
    }

    func fetchMeals() async throws -> [MealDTO] {
        try await fetchPaginated("meals/")
    }

    func fetchGoals() async throws -> [FitnessGoalDTO] {
        try await fetchPaginated("goals/")
    }

    func fetchDailyActivities() async throws -> [DailyActivityDTO] {
        try await fetchPaginated("daily-activities/")
    }

    func upsertWorkout(_ workout: WorkoutDTO) async throws {
        try await upsert(workout, collectionPath: "workouts/")
    }

    func upsertMeal(_ meal: MealDTO) async throws {
        try await upsert(meal, collectionPath: "meals/")
    }

    func upsertGoal(_ goal: FitnessGoalDTO) async throws {
        try await upsert(goal, collectionPath: "goals/")
    }

    func upsertDailyActivity(_ activity: DailyActivityDTO) async throws {
        try await upsert(activity, collectionPath: "daily-activities/")
    }

    func deleteWorkout(id: UUID) async throws {
        try await delete("workouts/\(id.uuidString)/")
    }

    func deleteMeal(id: UUID) async throws {
        try await delete("meals/\(id.uuidString)/")
    }

    func deleteGoal(id: UUID) async throws {
        try await delete("goals/\(id.uuidString)/")
    }

    private func fetchPaginated<Value: Decodable>(_ path: String) async throws -> [Value] {
        let (data, _) = try await send(path: path, method: "GET")
        return try decoder.decode(PaginatedResponse<Value>.self, from: data).results
    }

    private func upsert<Value: Encodable & Identifiable>(_ value: Value, collectionPath: String) async throws where Value.ID == UUID {
        do {
            _ = try await send(path: "\(collectionPath)\(value.id.uuidString)/", method: "PUT", body: value)
        } catch DjangoAPIError.requestFailed(404, _) {
            _ = try await send(path: collectionPath, method: "POST", body: value)
        }
    }

    private func delete(_ path: String) async throws {
        _ = try await send(path: path, method: "DELETE")
    }

    @discardableResult
    private func send(path: String, method: String, body: Encodable? = nil) async throws -> (Data, HTTPURLResponse) {
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept-Encoding")

        if let body {
            request.httpBody = try encoder.encode(AnyEncodable(body))
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw DjangoAPIError.invalidResponse
        }

        guard 200..<300 ~= httpResponse.statusCode else {
            throw DjangoAPIError.requestFailed(httpResponse.statusCode, String(data: data, encoding: .utf8) ?? "")
        }

        return (data, httpResponse)
    }
}

private struct AnyEncodable: Encodable {
    private let encodeValue: (Encoder) throws -> Void

    init(_ value: Encodable) {
        self.encodeValue = value.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeValue(encoder)
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleDouble(forKey key: Key) throws -> Double {
        if let double = try? decode(Double.self, forKey: key) {
            return double
        }

        if let string = try? decode(String.self, forKey: key), let double = Double(string) {
            return double
        }

        throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Expected a Double or numeric String")
    }
}

private extension JSONDecoder {
    static var fitnessDailyDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)

            if let date = ISO8601DateFormatter.withFractionalSeconds.date(from: value)
                ?? ISO8601DateFormatter.withoutFractionalSeconds.date(from: value)
                ?? DateFormatter.dateOnly.date(from: value) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(value)")
        }
        return decoder
    }
}

private extension JSONEncoder {
    static var fitnessDailyEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.withoutEscapingSlashes, .prettyPrinted]
        return encoder
    }
}

private extension ISO8601DateFormatter {
    static let withFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let withoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

private extension DateFormatter {
    static let dateOnly: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}