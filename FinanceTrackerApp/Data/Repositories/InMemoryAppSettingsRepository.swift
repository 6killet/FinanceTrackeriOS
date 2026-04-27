import Foundation

final class InMemoryAppSettingsRepository: AppSettingsRepository {
    private var settings: PersistedAppSettings
    private var values: [String: String] = [:]

    init(settings: PersistedAppSettings) {
        self.settings = settings
    }

    func get() -> PersistedAppSettings {
        settings
    }

    func save(_ settings: PersistedAppSettings) {
        self.settings = settings
    }

    func getValue(for key: String) -> String? {
        values[key]
    }

    func saveValue(_ value: String?, for key: String) {
        values[key] = value
    }
}
