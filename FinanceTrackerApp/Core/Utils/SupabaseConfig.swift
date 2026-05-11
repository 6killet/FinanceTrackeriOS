import Foundation

struct SupabaseConfig: Equatable {
    let projectURL: URL
    let publishableKey: String

    var restURL: URL {
        projectURL.appendingPathComponent("rest/v1")
    }

    static func load(bundle: Bundle = .main) -> SupabaseConfig? {
        guard
            let projectURLString = bundle.object(forInfoDictionaryKey: "SupabaseProjectURL") as? String,
            let projectURL = URL(string: projectURLString),
            let publishableKey = bundle.object(forInfoDictionaryKey: "SupabasePublishableKey") as? String,
            publishableKey.isEmpty == false
        else {
            return nil
        }

        return SupabaseConfig(
            projectURL: normalizedProjectURL(projectURL),
            publishableKey: publishableKey
        )
    }

    private static func normalizedProjectURL(_ url: URL) -> URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.path = ""
        components?.query = nil
        components?.fragment = nil
        return components?.url ?? url
    }
}
