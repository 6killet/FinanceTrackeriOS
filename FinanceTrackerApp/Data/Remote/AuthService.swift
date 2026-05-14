import Foundation
import Security

@MainActor
final class AuthService: ObservableObject {
    enum AuthState: Equatable {
        case guest
        case authenticated
    }

    enum AuthDisplayError: Equatable {
        case emailConfirmationRequired
        case incompleteResponse
        case invalidCredentials
        case accountExists
        case weakPassword
        case invalidEmail
        case signupDisabled
        case tooManyAttempts
        case network
        case createFailed
        case loginFailed
    }

    struct Session: Equatable {
        let accessToken: String
        let refreshToken: String
        let userId: UUID
        let email: String?
        let createdAt: Date?
        let expiresAt: Date?

        var needsRefresh: Bool {
            guard let expiresAt else { return false }
            return expiresAt <= Date().addingTimeInterval(60)
        }

        func updatingEmail(_ email: String?) -> Session {
            Session(
                accessToken: accessToken,
                refreshToken: refreshToken,
                userId: userId,
                email: email,
                createdAt: createdAt,
                expiresAt: expiresAt
            )
        }
    }

    struct Credentials {
        let email: String
        let password: String

        static func loadDebugCredentials(environment: [String: String] = ProcessInfo.processInfo.environment) -> Credentials? {
            guard
                let email = environment["SUPABASE_TEST_EMAIL"],
                email.isEmpty == false,
                let password = environment["SUPABASE_TEST_PASSWORD"],
                password.isEmpty == false
            else {
                return nil
            }

            return Credentials(email: email, password: password)
        }
    }

    @Published private(set) var session: Session?
    @Published private(set) var authState: AuthState = .guest
    @Published private(set) var lastAuthError: AuthDisplayError?

    private let config: SupabaseConfig
    private let urlSession: URLSession
    private let sessionStore: SupabaseSessionStore

    init(
        config: SupabaseConfig,
        urlSession: URLSession = .shared,
        sessionStore: SupabaseSessionStore = KeychainSupabaseSessionStore()
    ) {
        self.config = config
        self.urlSession = urlSession
        self.sessionStore = sessionStore
    }

    @discardableResult
    func signUp(email: String, password: String) async -> Session? {
        lastAuthError = nil
        return await authenticate(path: "signup", credentials: Credentials(email: email, password: password), logContext: "signUp")
    }

    @discardableResult
    func signIn(email: String, password: String) async -> Session? {
        lastAuthError = nil
        return await authenticate(url: tokenURL(), credentials: Credentials(email: email, password: password), logContext: "signIn")
    }

    func signOut() {
        session = nil
        authState = .guest
        lastAuthError = nil
        sessionStore.delete()
    }

    func getCurrentSession() -> Session? {
        session
    }

    func getCurrentUserId() -> UUID? {
        session?.userId
    }

    func getAccessToken() -> String? {
        session?.accessToken
    }

    func getCurrentUserEmail() -> String? {
        session?.email
    }

    func getCurrentUserCreatedAt() -> Date? {
        session?.createdAt
    }

    func getLastAuthError() -> AuthDisplayError? {
        lastAuthError
    }

    @discardableResult
    func restoreSessionIfAvailable() async -> Session? {
        guard let storedSession = sessionStore.load() else {
            return nil
        }

        if storedSession.needsRefresh {
            return await refreshSession(storedSession)
        }

        applySession(storedSession)
        print("Supabase auth restored from Keychain")
        return storedSession
    }

    @discardableResult
    func getValidSession() async -> Session? {
        if let session {
            guard session.needsRefresh else { return session }
            return await refreshSession(session)
        }

        return await restoreSessionIfAvailable()
    }

    func upsertProfile(from userProfile: UserProfile) async {
        guard let session = await getValidSession() else {
            print("Supabase profile upsert skipped: user is not authenticated")
            return
        }

        do {
            let payload: [String: Any] = [
                "id": session.userId.uuidString,
                "language": userProfile.language,
                "timezone": TimeZone.current.identifier,
                "base_currency": userProfile.baseCurrency,
                "onboarding_completed": userProfile.onboardingCompleted
            ]
            let (data, response) = try await urlSession.data(for: makeProfileUpsertRequest(payload: payload, accessToken: session.accessToken))
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase profile upsert failed: invalid response")
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase profile upsert status \(httpResponse.statusCode): \(responseBody(from: data))")
                return
            }

            print("Supabase profile upsert OK")
        } catch {
            print("Supabase profile upsert failed: \(error.localizedDescription)")
        }
    }

    @discardableResult
    func updateEmail(_ email: String) async -> Bool {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedEmail.isEmpty == false else { return false }
        guard let session = await getValidSession() else {
            print("Supabase email update skipped: user is not authenticated")
            return false
        }

        do {
            let (data, response) = try await urlSession.data(
                for: makeUpdateUserRequest(payload: ["email": trimmedEmail], accessToken: session.accessToken)
            )
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase email update failed: invalid response")
                return false
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase email update status \(httpResponse.statusCode): \(responseBody(from: data))")
                return false
            }

            applySession(session.updatingEmail(trimmedEmail))
            print("Supabase email update requested")
            return true
        } catch {
            print("Supabase email update failed: \(error.localizedDescription)")
            return false
        }
    }

    @discardableResult
    func updatePassword(_ password: String) async -> Bool {
        guard password.count >= 6 else { return false }
        guard let session = await getValidSession() else {
            print("Supabase password update skipped: user is not authenticated")
            return false
        }

        do {
            let (data, response) = try await urlSession.data(
                for: makeUpdateUserRequest(payload: ["password": password], accessToken: session.accessToken)
            )
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase password update failed: invalid response")
                return false
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase password update status \(httpResponse.statusCode): \(responseBody(from: data))")
                return false
            }

            print("Supabase password update OK")
            return true
        } catch {
            print("Supabase password update failed: \(error.localizedDescription)")
            return false
        }
    }

    @discardableResult
    func deleteAccount() async -> Bool {
        guard let session = await getValidSession() else {
            print("Supabase account delete skipped: user is not authenticated")
            return false
        }

        do {
            let (data, response) = try await urlSession.data(for: makeDeleteAccountRequest(accessToken: session.accessToken))
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase account delete failed: invalid response")
                return false
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase account delete status \(httpResponse.statusCode): \(responseBody(from: data))")
                return false
            }

            signOut()
            print("Supabase account deleted")
            return true
        } catch {
            print("Supabase account delete failed: \(error.localizedDescription)")
            return false
        }
    }

    @discardableResult
    func signInOrSignUpForDebugIfAvailable() async -> Session? {
#if DEBUG
        guard let credentials = Credentials.loadDebugCredentials() else {
            print("Supabase auth skipped: set SUPABASE_TEST_EMAIL and SUPABASE_TEST_PASSWORD")
            return nil
        }

        if let session = await signIn(email: credentials.email, password: credentials.password) {
            return session
        }

        _ = await signUp(email: credentials.email, password: credentials.password)
        return await signIn(email: credentials.email, password: credentials.password)
#else
        return nil
#endif
    }

    private func authenticate(
        path: String,
        credentials: Credentials,
        logContext: String
    ) async -> Session? {
        await authenticate(url: authURL(path: path), credentials: credentials, logContext: logContext)
    }

    private func authenticate(
        url: URL,
        credentials: Credentials,
        logContext: String
    ) async -> Session? {
        do {
            let (data, response) = try await urlSession.data(for: makeAuthRequest(url: url, credentials: credentials))
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase auth \(logContext) failed: invalid response")
                return nil
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase auth \(logContext) status \(httpResponse.statusCode): \(responseBody(from: data))")
                lastAuthError = authError(from: data, statusCode: httpResponse.statusCode, logContext: logContext)
                return nil
            }

            guard let authSession = decodeSession(from: data) else {
                print("Supabase auth \(logContext) failed: missing access token or user id")
                if logContext == "signUp" {
                    lastAuthError = .emailConfirmationRequired
                } else {
                    lastAuthError = .incompleteResponse
                }
                return nil
            }

            applySession(authSession)
            lastAuthError = nil
            return authSession
        } catch {
            print("Supabase auth \(logContext) failed: \(error.localizedDescription)")
            lastAuthError = .network
            return nil
        }
    }

    private func refreshSession(_ session: Session) async -> Session? {
        do {
            let (data, response) = try await urlSession.data(for: makeRefreshRequest(refreshToken: session.refreshToken))
            guard let httpResponse = response as? HTTPURLResponse else {
                print("Supabase auth refresh failed: invalid response")
                return nil
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                print("Supabase auth refresh status \(httpResponse.statusCode): \(responseBody(from: data))")
                signOut()
                return nil
            }

            guard let refreshedSession = decodeSession(from: data) else {
                print("Supabase auth refresh failed: missing access token or user id")
                signOut()
                return nil
            }

            applySession(refreshedSession)
            print("Supabase auth session refreshed")
            return refreshedSession
        } catch {
            print("Supabase auth refresh failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func applySession(_ newSession: Session) {
        session = newSession
        authState = .authenticated
        sessionStore.save(newSession)
    }

    private func makeAuthRequest(url: URL, credentials: Credentials) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "email": credentials.email,
            "password": credentials.password
        ])
        return request
    }

    private func makeRefreshRequest(refreshToken: String) -> URLRequest {
        var request = URLRequest(url: refreshTokenURL())
        request.httpMethod = "POST"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "refresh_token": refreshToken
        ])
        return request
    }

    private func makeUpdateUserRequest(payload: [String: Any], accessToken: String) -> URLRequest {
        var request = URLRequest(url: authURL(path: "user"))
        request.httpMethod = "PATCH"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        return request
    }

    private func makeDeleteAccountRequest(accessToken: String) -> URLRequest {
        var request = URLRequest(url: config.projectURL.appendingPathComponent("functions/v1/delete-account"))
        request.httpMethod = "POST"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [:])
        return request
    }

    private func makeProfileUpsertRequest(payload: [String: Any], accessToken: String) -> URLRequest {
        var components = URLComponents(
            url: config.restURL.appendingPathComponent("profiles"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "on_conflict", value: "id")
        ]

        var request = URLRequest(url: components?.url ?? config.restURL.appendingPathComponent("profiles"))
        request.httpMethod = "POST"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        return request
    }

    private func decodeSession(from data: Data) -> Session? {
        guard
            let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let accessToken = payload["access_token"] as? String,
            accessToken.isEmpty == false,
            let refreshToken = payload["refresh_token"] as? String,
            refreshToken.isEmpty == false,
            let user = payload["user"] as? [String: Any],
            let userIdString = user["id"] as? String,
            let userId = UUID(uuidString: userIdString)
        else {
            return nil
        }

        return Session(
            accessToken: accessToken,
            refreshToken: refreshToken,
            userId: userId,
            email: user["email"] as? String,
            createdAt: date(fromISO8601String: user["created_at"] as? String),
            expiresAt: expiresAt(from: payload)
        )
    }

    private func authError(from data: Data, statusCode: Int, logContext: String) -> AuthDisplayError {
        guard let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return logContext == "signUp" ? .createFailed : .loginFailed
        }

        let code = (payload["error_code"] as? String)
            ?? (payload["code"] as? String)
            ?? (payload["error"] as? String)
            ?? ""
        let message = (payload["msg"] as? String)
            ?? (payload["message"] as? String)
            ?? (payload["error_description"] as? String)
            ?? ""
        let normalized = "\(code) \(message)".lowercased()

        if normalized.contains("invalid_credentials") || normalized.contains("invalid login credentials") {
            return .invalidCredentials
        }

        if normalized.contains("already") || normalized.contains("email_exists") || normalized.contains("user_already_exists") {
            return .accountExists
        }

        if normalized.contains("weak_password") || normalized.contains("password") && normalized.contains("6") {
            return .weakPassword
        }

        if normalized.contains("email") && (normalized.contains("invalid") || normalized.contains("valid")) {
            return .invalidEmail
        }

        if normalized.contains("signup_disabled") || normalized.contains("signups not allowed") {
            return .signupDisabled
        }

        if statusCode == 429 {
            return .tooManyAttempts
        }

        return logContext == "signUp" ? .createFailed : .loginFailed
    }

    private func date(fromISO8601String value: String?) -> Date? {
        guard let value else { return nil }
        return Self.isoFormatter.date(from: value)
    }

    private func expiresAt(from payload: [String: Any]) -> Date? {
        if let rawExpiresAt = payload["expires_at"] as? NSNumber {
            return Date(timeIntervalSince1970: rawExpiresAt.doubleValue)
        }

        if let expiresIn = payload["expires_in"] as? NSNumber {
            return Date().addingTimeInterval(expiresIn.doubleValue)
        }

        return nil
    }

    private func authURL(path: String) -> URL {
        config.projectURL
            .appendingPathComponent("auth/v1")
            .appendingPathComponent(path)
    }

    private func tokenURL() -> URL {
        var components = URLComponents(
            url: authURL(path: "token"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "grant_type", value: "password")
        ]
        return components?.url ?? authURL(path: "token")
    }

    private func refreshTokenURL() -> URL {
        var components = URLComponents(
            url: authURL(path: "token"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "grant_type", value: "refresh_token")
        ]
        return components?.url ?? authURL(path: "token")
    }

    private func responseBody(from data: Data) -> String {
        String(data: data, encoding: .utf8) ?? "<non-utf8 body>"
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

protocol SupabaseSessionStore {
    func load() -> AuthService.Session?
    func save(_ session: AuthService.Session)
    func delete()
}

final class KeychainSupabaseSessionStore: SupabaseSessionStore {
    private struct StoredSession: Codable {
        let accessToken: String
        let refreshToken: String
        let userId: UUID
        let email: String?
        let createdAt: Date?
        let expiresAt: Date?
    }

    private let service = "FinanceTrackerApp.SupabaseAuth"
    private let account = "session"

    func load() -> AuthService.Session? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        guard let storedSession = try? JSONDecoder().decode(StoredSession.self, from: data) else {
            delete()
            return nil
        }

        return AuthService.Session(
            accessToken: storedSession.accessToken,
            refreshToken: storedSession.refreshToken,
            userId: storedSession.userId,
            email: storedSession.email,
            createdAt: storedSession.createdAt,
            expiresAt: storedSession.expiresAt
        )
    }

    func save(_ session: AuthService.Session) {
        let storedSession = StoredSession(
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
            userId: session.userId,
            email: session.email,
            createdAt: session.createdAt,
            expiresAt: session.expiresAt
        )
        guard let data = try? JSONEncoder().encode(storedSession) else { return }

        var query = baseQuery
        let attributes: [String: Any] = [kSecValueData as String: data]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            query[kSecValueData as String] = data
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(query as CFDictionary, nil)
        }
    }

    func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
