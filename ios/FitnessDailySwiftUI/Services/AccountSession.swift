import Foundation
import Security

enum FitnessEndpoint {
    static var url: URL? {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "FitnessAPIBaseURL") as? String,
           let url = URL(string: raw), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil,
           url.query == nil, url.fragment == nil, raw.hasSuffix("/api/") {
            return url
        }
        #if DEBUG && targetEnvironment(simulator)
        return URL(string: "http://127.0.0.1:8000/api/")
        #else
        return nil
        #endif
    }
}

enum TokenVault {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Bundle.main.bundleIdentifier ?? "FitnessDaily",
         kSecAttrAccount as String: FitnessEndpoint.url?.absoluteString ?? "not-configured"]
    }
    static func read() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        var output: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &output) == errSecSuccess, let data = output as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func store(_ value: String) -> Bool {
        let fields: [String: Any] = [kSecValueData as String: Data(value.utf8), kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if status == errSecItemNotFound { return SecItemAdd(query.merging(fields) { _, new in new } as CFDictionary, nil) == errSecSuccess }
        return status == errSecSuccess
    }
    static func clear() { SecItemDelete(query as CFDictionary) }
}

struct AccountUserDTO: Codable, Identifiable, Equatable {
    let id: Int
    let username: String
    let firstName: String
    let lastName: String
    let email: String

    var displayName: String {
        let fullName = [firstName, lastName]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return fullName.isEmpty ? username : fullName
    }
}

struct AccountCountsDTO: Codable, Equatable {
    let workouts: Int
    let meals: Int
    let goals: Int
    let dailyActivities: Int

    var totalCoreItems: Int {
        workouts + meals + goals + dailyActivities
    }
}

struct DetailedSyncCountsDTO: Codable, Equatable {
    let workouts: Int?
    let meals: Int?
    let goals: Int?
    let dailyActivities: Int?
    let workoutPlans: Int?
    let workoutSessions: Int?
    let badgesEarned: Int?
    let chatMessages: Int?
}

struct SyncStatusDTO: Codable, Equatable {
    let serverTime: String
    let latestServerUpdate: String?
    let user: AccountUserDTO
    let counts: DetailedSyncCountsDTO
}

struct AuthResponseDTO: Codable, Equatable {
    let token: String
    let user: AccountUserDTO
    let counts: AccountCountsDTO
}

struct LoginRequestDTO: Encodable {
    let username: String
    let password: String
}

struct RegisterRequestDTO: Encodable {
    let username: String
    let email: String
    let password: String
    let firstName: String
    let lastName: String
}

enum AccountSessionError: LocalizedError {
    case invalidResponse
    case requestFailed(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Something went wrong while signing in. Please try again."
        case .requestFailed(_, let body):
            let cleanMessage = body.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleanMessage.isEmpty || cleanMessage.hasPrefix("{") || cleanMessage.hasPrefix("[") {
                return "Please check your details and try again."
            }
            return cleanMessage
        }
    }
}

@MainActor
final class AccountSession: ObservableObject {
    static let shared = AccountSession()

    private static let tokenStorageKey = "djangoAuthToken"
    private static let usernameStorageKey = "djangoUsername"

    @Published private(set) var token: String?
    @Published private(set) var user: AccountUserDTO?
    @Published private(set) var counts: AccountCountsDTO?
    @Published private(set) var syncStatus: SyncStatusDTO?
    @Published private(set) var lastSyncCheck: Date?
    @Published private(set) var isLoading = false
    @Published var statusMessage: String?

    private var baseURL: URL? { FitnessEndpoint.url }
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    var isAuthenticated: Bool {
        token?.isEmpty == false
    }

    var savedUsername: String {
        UserDefaults.standard.string(forKey: Self.usernameStorageKey) ?? ""
    }

    var hasStoredToken: Bool {
        token?.isEmpty == false
    }

    init(session: URLSession = .shared) {
        self.session = session
        self.decoder = JSONDecoder.accountDecoder
        self.encoder = JSONEncoder.accountEncoder
        self.token = TokenVault.read()
        #if targetEnvironment(simulator)
        if FitnessEndpoint.url?.host == "127.0.0.1", let legacy = UserDefaults.standard.string(forKey: Self.tokenStorageKey) {
            self.token = legacy
        }
        #endif
        UserDefaults.standard.removeObject(forKey: Self.tokenStorageKey)
    }

    func bootstrap() async {
        guard isAuthenticated else { return }
        do {
            let response: AuthResponseDTO = try await send(path: "auth/me/", method: "GET")
            apply(response)
            try? await fetchSyncStatus()
        } catch AccountSessionError.requestFailed(let code, _) where code == 401 || code == 403 {
            clearSession()
            statusMessage = "Session expired. Please sign in again."
        } catch {
            token = nil
            user = nil
            statusMessage = "Can’t connect. Reopen the app when you’re online to try again."
        }
    }

    func fetchSyncStatus() async throws {
        guard let activeToken = token, !activeToken.isEmpty else { return }
        let status: SyncStatusDTO = try await send(path: "sync/status/", method: "GET")
        guard token == activeToken, status.user.id == user?.id, !Task.isCancelled else { return }
        syncStatus = status
        lastSyncCheck = Date()
    }

    func login(username: String, password: String) async {
        await authenticate(
            path: "auth/login/",
            body: LoginRequestDTO(username: username.trimmingCharacters(in: .whitespacesAndNewlines), password: password),
            successMessage: "Signed in and ready to sync."
        )
    }

    func register(username: String, email: String, password: String, firstName: String = "", lastName: String = "") async {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUsername.isEmpty else {
            statusMessage = "Enter a username."
            return
        }
        guard password.count >= 8 else {
            statusMessage = "Use at least 8 characters for your password."
            return
        }

        await authenticate(
            path: "auth/register/",
            body: RegisterRequestDTO(
                username: trimmedUsername,
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                firstName: firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                lastName: lastName.trimmingCharacters(in: .whitespacesAndNewlines)
            ),
            successMessage: "Account created and ready to sync."
        )
    }

    func deleteAccount(password: String) async throws {
        guard let id = user?.id, !password.isEmpty else { throw AccountSessionError.invalidResponse }
        let _: EmptyResponse = try await send(path: "auth/me/", method: "DELETE", body: ["password": password])
        UserDefaults.standard.removeObject(forKey: "today.preferences.\(id)")
        UserDefaults.standard.removeObject(forKey: Self.usernameStorageKey)
        clearSession()
        statusMessage = "Account deleted."
    }

    func logout() async {
        guard isAuthenticated else {
            clearSession()
            return
        }

        do {
            let _: EmptyResponse = try await send(path: "auth/logout/", method: "POST")
        } catch {
            // Clear locally even if the server is offline; a stale token should not block sign-out.
        }

        clearSession()
        statusMessage = "Signed out. Local data stays on this device."
    }

    private func authenticate<Body: Encodable>(path: String, body: Body, successMessage: String) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: AuthResponseDTO = try await send(path: path, method: "POST", body: body)
            apply(response)
            statusMessage = successMessage
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func apply(_ response: AuthResponseDTO) {
        token = response.token
        user = response.user
        counts = response.counts
        if !TokenVault.store(response.token) { TokenVault.clear() }
        UserDefaults.standard.set(response.user.username, forKey: Self.usernameStorageKey)
    }

    private func clearSession() {
        UserDefaults.standard.removeObject(forKey: HealthKitManager.ownerKey)
        TokenVault.clear()
        token = nil
        user = nil
        counts = nil
        syncStatus = nil
        lastSyncCheck = nil
        UserDefaults.standard.removeObject(forKey: Self.tokenStorageKey)
    }

    private func send<ResponseValue: Decodable>(path: String, method: String, body: Encodable? = nil) async throws -> ResponseValue {
        guard let baseURL else { throw AccountSessionError.requestFailed(0, "Account service is not configured for this build.") }
        let url = baseURL.appending(path: path)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if let token, !token.isEmpty {
            request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")
        }

        if let body {
            request.httpBody = try encoder.encode(body)
        }

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AccountSessionError.invalidResponse
        }

        guard 200..<300 ~= httpResponse.statusCode else {
            let serverMessage = Self.readableErrorMessage(from: data, decoder: decoder)
            throw AccountSessionError.requestFailed(httpResponse.statusCode, serverMessage)
        }

        if data.isEmpty {
            return EmptyResponse() as! ResponseValue
        }

        return try decoder.decode(ResponseValue.self, from: data)
    }

    private static func readableErrorMessage(from data: Data, decoder: JSONDecoder) -> String {
        if let detail = try? decoder.decode(ServerErrorResponse.self, from: data).detail,
           !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return detail
        }

        if let object = try? JSONSerialization.jsonObject(with: data),
           let dictionary = object as? [String: Any] {
            let messages = dictionary.flatMap { key, value -> [String] in
                let label = readableFieldName(key)
                if let values = value as? [String] {
                    return values.map { label.isEmpty ? $0 : "\(label): \($0)" }
                }
                if let value = value as? String {
                    return [label.isEmpty ? value : "\(label): \(value)"]
                }
                return []
            }

            if !messages.isEmpty {
                return messages.joined(separator: "\n")
            }
        }

        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func readableFieldName(_ key: String) -> String {
        switch key {
        case "password": return "Password"
        case "username": return "Username"
        case "email": return "Email"
        case "first_name": return "First name"
        case "last_name": return "Last name"
        case "non_field_errors", "detail": return ""
        default: return key.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

private struct EmptyResponse: Codable { }

private struct ServerErrorResponse: Decodable {
    let detail: String
}

private extension JSONDecoder {
    static var accountDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}

private extension JSONEncoder {
    static var accountEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }
}
