import Foundation

struct SupabaseHTTPClient {
    private let config: SupabaseConfig
    private let urlSession: URLSession

    init(config: SupabaseConfig, urlSession: URLSession = .shared) {
        self.config = config
        self.urlSession = urlSession
    }

#if DEBUG
    func testConnection() {
        Task {
            do {
                let (_, response) = try await urlSession.data(for: makeConnectionTestRequest())
                guard let httpResponse = response as? HTTPURLResponse else {
                    print("Supabase connection failed: invalid response")
                    return
                }

                switch httpResponse.statusCode {
                case 200:
                    print("Supabase connection OK")
                case 401, 403:
                    print("Auth/RLS expected or key issue")
                default:
                    print("Supabase connection unexpected status: \(httpResponse.statusCode)")
                }
            } catch {
                print("Supabase connection failed: \(error.localizedDescription)")
            }
        }
    }

    private func makeConnectionTestRequest() -> URLRequest {
        var components = URLComponents(
            url: config.restURL.appendingPathComponent("transactions"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "select", value: "id"),
            URLQueryItem(name: "limit", value: "1")
        ]

        var request = URLRequest(url: components?.url ?? config.restURL.appendingPathComponent("transactions"))
        request.httpMethod = "GET"
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(config.publishableKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }
#endif
}
