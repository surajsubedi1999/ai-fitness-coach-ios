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
    var durationSeconds: Int?
    var caloriesBurned: Int
    var date: Date
    var isFavorite: Bool

    init(id: UUID, name: String, type: String, durationMinutes: Int, caloriesBurned: Int, date: Date, isFavorite: Bool) {
        self.id = id
        self.name = name
        self.type = type
        self.durationMinutes = durationMinutes
        self.caloriesBurned = caloriesBurned
        self.date = date
        self.isFavorite = isFavorite
    }
}

// Older Django servers encode decimal fields as JSON strings.
@propertyWrapper struct APINumber: Codable {
    var wrappedValue: Double
    init(wrappedValue: Double) { self.wrappedValue = wrappedValue }
    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let number = try? value.decode(Double.self) { wrappedValue = number }
        else if let number = Double(try value.decode(String.self)), number.isFinite { wrappedValue = number }
        else { throw DecodingError.dataCorruptedError(in: value, debugDescription: "Invalid numeric field") }
    }
    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        try value.encode(wrappedValue)
    }
}

struct MealDTO: Codable, Identifiable {
    var id: UUID
    var name: String
    var type: String
    var calories: Int
    @APINumber var protein: Double
    @APINumber var carbs: Double
    @APINumber var fat: Double
    var date: Date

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
}

struct FitnessGoalDTO: Codable, Identifiable {
    var id: UUID
    var title: String
    var goalDescription: String
    @APINumber var targetValue: Double
    @APINumber var currentValue: Double
    var unit: String
    var type: String
    var startDate: Date
    var endDate: Date
    var isCompleted: Bool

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
}

struct DailyActivityDTO: Codable, Identifiable {
    var id: UUID
    var date: Date
    var steps: Int
    var activeMinutes: Int
    var caloriesBurned: Int
    @APINumber var distanceKilometers: Double

    init(id: UUID, date: Date, steps: Int, activeMinutes: Int, caloriesBurned: Int, distanceKilometers: Double) {
        self.id = id
        self.date = date
        self.steps = steps
        self.activeMinutes = activeMinutes
        self.caloriesBurned = caloriesBurned
        self.distanceKilometers = distanceKilometers
    }
}

enum DjangoAPIError: LocalizedError {
    case invalidResponse
    case requestFailed(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "Something went wrong while syncing. Please try again."
        case .requestFailed(_, let body):
            body.isEmpty ? "Sync failed. Please try again." : body
        }
    }
}

final class DjangoAPIClient {
    private let token: String

    private var baseURL: URL? { FitnessEndpoint.url }

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(token: String, session: URLSession = .shared) {
        self.token = token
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
        var rows: [Value] = []
        var page = 1
        while true {
            let (data, _) = try await send(path: path, method: "GET", page: page)
            let batch = try decoder.decode(PaginatedResponse<Value>.self, from: data)
            rows.append(contentsOf: batch.results)
            if batch.next == nil { return rows }
            guard !batch.results.isEmpty else { throw DjangoAPIError.invalidResponse }
            page += 1 // Never send credentials to a server-supplied next URL.
        }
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
    private func send(path: String, method: String, body: Encodable? = nil, page: Int? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let baseURL else { throw URLError(.badURL) }
        var url = baseURL.appending(path: path)
        if let page { url.append(queryItems: [URLQueryItem(name: "page", value: String(page))]) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try Task.checkCancellation()
        request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")

        if let body {
            request.httpBody = try encoder.encode(body)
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
