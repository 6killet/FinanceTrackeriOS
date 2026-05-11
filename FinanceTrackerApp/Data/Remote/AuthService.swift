import Foundation

@MainActor
final class AuthService: ObservableObject {
    struct Session: Equatable {
        let accessToken: String
        let userId: UUID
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

    private let config: SupabaseConfig
    private let urlSession: URLSession

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
    }

    @discardableResult
    func signUp(email: String, password: String) async -> Session? {
        await authenticate(path: "signup", credentials: Credentials(email: email, password: password), logContext: "signUp")
    }

    @discardableResult
    func signIn(email: String, password: String) async -> Session? {
        await authenticate(url: tokenURL(), credentials: Credentials(email: email, password: password), logContext: "signIn")
    }

    func signOut() {
        session = nil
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

    func upsertProfile(from userProfile: UserProfile) async {
        guard let session else {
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
                return nil
            }

            guard let authSession = decodeSession(from: data) else {
                print("Supabase auth \(logContext) failed: missing access token or user id")
                return nil
            }

            session = authSession
            return authSession
        } catch {
            print("Supabase auth \(logContext) failed: \(error.localizedDescription)")
            return nil
        }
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
            let user = payload["user"] as? [String: Any],
            let userIdString = user["id"] as? String,
            let userId = UUID(uuidString: userIdString)
        else {
            return nil
        }

        return Session(accessToken: accessToken, userId: userId)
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

    private func responseBody(from data: Data) -> String {
        String(data: data, encoding: .utf8) ?? "<non-utf8 body>"
    }
}
