import Foundation

struct AIPaginatedResponse<Value: Decodable>: Decodable {
    let count: Int?
    let next: String?
    let previous: String?
    let results: [Value]
}

struct AIWorkoutExerciseDTO: Codable, Hashable, Identifiable {
    var id: String { exercise }
    let exercise: String
    let sets: Int?
    let repsRange: String?
    let restSeconds: Int?
    let instructions: String?
    let videoURL: String?
}

struct AIWorkoutPlanDTO: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let description: String?
    let exercisesJson: [AIWorkoutExerciseDTO]
    let difficulty: String
    let durationMinutes: Int
    let equipmentRequired: String
    let warmupExercises: [String]
    let cooldownExercises: [String]
    let tags: [String]
    let isFeatured: Bool?
    let createdAt: Date?
}

struct AIExerciseLibraryDTO: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let category: String
    let instructions: String
    let videoURL: String?
    let images: [String]
    let progressions: [String]
    let regressions: [String]
    let equipment: String
    let equipmentAlternatives: [String]
    let musclesTargeted: [String]
    let rpeScale: String
    let modifications: [String]
    let commonMistakes: [String]
    let formTips: [String]
    let difficulty: String
    let tags: [String]
}

struct AIChallengeDTO: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let description: String
    let goalType: String
    let goalTarget: String
    let targetValue: String
    let startDate: Date?
    let endDate: Date?
    let participants: [String]
    let status: String
}

struct AIBadgeDTO: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let description: String
    let icon: String
    let rarity: String
    let category: String
    let requirements: Int
    let pointsValue: Int
    let isActive: Bool?
}

struct AIWorkoutGenerationRequest: Encodable {
    let goal: String
    let fitnessLevel: String
    let equipment: String
    let duration: Int
    let location: String
    let energy: String
    let focus: [String]
    let avoid: [String]
}

struct AIWorkoutGenerationResponse: Decodable {
    let message: String
    let fallback: Bool
    let plan: AIWorkoutPlanDTO
}

struct AIChatMessageDTO: Codable, Identifiable, Hashable {
    let id: UUID
    let role: String
    let content: String
    let model: String
    let createdAt: Date?
}

struct AIChatHistoryResponse: Decodable {
    let model: String
    let messages: [AIChatMessageDTO]
}

struct AIChatRequest: Encodable {
    let message: String
}

struct AIChatResponse: Decodable {
    let reply: String
    let model: String
    let contextCounts: AIChatContextCounts?
    let messages: [AIChatMessageDTO]
}

struct AIChatContextCounts: Codable, Hashable {
    let workouts: Int?
    let meals: Int?
    let goals: Int?
    let dailyActivities: Int?
    let workoutPlans: Int?
    let workoutSessions: Int?
    let badgesEarned: Int?
    let chatMessages: Int?
}

enum AICoachAPIError: LocalizedError {
    case invalidResponse
    case requestFailed(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "Something went wrong with your coach. Please try again."
        case .requestFailed:
            "Coach request failed. Please try again."
        }
    }
}

final class AICoachService {
    static let shared = AICoachService()

    private var baseURL: URL? { FitnessEndpoint.url }

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder.aiCoachDecoder
        self.encoder = JSONEncoder.aiCoachEncoder
    }

    func generateWorkout(_ request: AIWorkoutGenerationRequest) async throws -> AIWorkoutPlanDTO {
        let response: AIWorkoutGenerationResponse = try await send(
            path: "workout-plans/generate/",
            method: "POST",
            body: request
        )
        return response.plan
    }

    func fetchWorkoutPlans() async throws -> [AIWorkoutPlanDTO] {
        try await fetchPaginated("workout-plans/")
    }

    func fetchExercises() async throws -> [AIExerciseLibraryDTO] {
        try await fetchPaginated("exercises/library/")
    }

    func fetchChallenges() async throws -> [AIChallengeDTO] {
        try await fetchPaginated("challenges/")
    }

    func fetchBadges() async throws -> [AIBadgeDTO] {
        try await fetchPaginated("badges/")
    }

    func fetchChatHistory() async throws -> [AIChatMessageDTO] {
        let response: AIChatHistoryResponse = try await send(path: "coach/chat/", method: "GET")
        return response.messages
    }

    func sendChatMessage(_ message: String) async throws -> AIChatResponse {
        try await send(path: "coach/chat/", method: "POST", body: AIChatRequest(message: message))
    }

    private func fetchPaginated<Value: Decodable>(_ path: String) async throws -> [Value] {
        let response: AIPaginatedResponse<Value> = try await send(path: path, method: "GET")
        return response.results
    }

    private func send<ResponseValue: Decodable>(path: String, method: String, body: Encodable? = nil) async throws -> ResponseValue {
        guard let baseURL else { throw URLError(.badURL) }
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        guard let token = await AccountSession.shared.token, !token.isEmpty else { throw URLError(.userAuthenticationRequired) }
        request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")

        if let body {
            request.httpBody = try encoder.encode(body)
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AICoachAPIError.invalidResponse
        }

        guard 200..<300 ~= httpResponse.statusCode else {
            throw AICoachAPIError.requestFailed(
                httpResponse.statusCode,
                String(data: data, encoding: .utf8) ?? ""
            )
        }

        return try decoder.decode(ResponseValue.self, from: data)
    }
}

private extension JSONDecoder {
    static var aiCoachDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)

            if let date = ISO8601DateFormatter.aiWithFractionalSeconds.date(from: value)
                ?? ISO8601DateFormatter.aiWithoutFractionalSeconds.date(from: value)
                ?? DateFormatter.aiDateOnly.date(from: value) {
                return date
            }

            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(value)")
        }
        return decoder
    }
}

private extension JSONEncoder {
    static var aiCoachEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension ISO8601DateFormatter {
    static let aiWithFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let aiWithoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

private extension DateFormatter {
    static let aiDateOnly: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}
