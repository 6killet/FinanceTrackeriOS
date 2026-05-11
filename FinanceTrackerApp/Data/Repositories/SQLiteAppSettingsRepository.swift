import Foundation
import SQLite3

final class SQLiteAppSettingsRepository: AppSettingsRepository {
    private let database: SQLiteDatabase
    private let defaultSettings: PersistedAppSettings

    init(database: SQLiteDatabase, defaultSettings: PersistedAppSettings) {
        self.database = database
        self.defaultSettings = defaultSettings
        ensureDefaultsIfNeeded()
    }

    func get() -> PersistedAppSettings {
        let values = loadValues()

        return PersistedAppSettings(
            appLanguageRawValue: values[Keys.appLanguage] ?? defaultSettings.appLanguageRawValue,
            appThemeModeRawValue: values[Keys.appThemeMode] ?? defaultSettings.appThemeModeRawValue,
            homeStreakStyleRawValue: values[Keys.homeStreakStyle] ?? defaultSettings.homeStreakStyleRawValue,
            adminModeEnabled: boolValue(for: Keys.adminMode, values: values, defaultValue: defaultSettings.adminModeEnabled),
            mockDataEnabled: boolValue(for: Keys.mockData, values: values, defaultValue: defaultSettings.mockDataEnabled),
            activeCurrencies: currenciesValue(for: Keys.activeCurrencies, values: values, defaultValue: defaultSettings.activeCurrencies),
            keepsCategoryPickerExpanded: boolValue(
                for: Keys.keepsCategoryPickerExpanded,
                values: values,
                defaultValue: defaultSettings.keepsCategoryPickerExpanded
            ),
            accountsEnabled: boolValue(for: Keys.accountsEnabled, values: values, defaultValue: defaultSettings.accountsEnabled),
            quickEntryAutoOpenEnabled: boolValue(
                for: Keys.quickEntryAutoOpenEnabled,
                values: values,
                defaultValue: defaultSettings.quickEntryAutoOpenEnabled
            )
        )
    }

    func save(_ settings: PersistedAppSettings) {
        do {
            try database.inTransaction {
                try upsertValue(settings.appLanguageRawValue, for: Keys.appLanguage)
                try upsertValue(settings.appThemeModeRawValue, for: Keys.appThemeMode)
                try upsertValue(settings.homeStreakStyleRawValue, for: Keys.homeStreakStyle)
                try upsertValue(settings.adminModeEnabled ? "1" : "0", for: Keys.adminMode)
                try upsertValue(settings.mockDataEnabled ? "1" : "0", for: Keys.mockData)
                try upsertValue(settings.activeCurrencies.joined(separator: ","), for: Keys.activeCurrencies)
                try upsertValue(settings.keepsCategoryPickerExpanded ? "1" : "0", for: Keys.keepsCategoryPickerExpanded)
                try upsertValue(settings.accountsEnabled ? "1" : "0", for: Keys.accountsEnabled)
                try upsertValue(settings.quickEntryAutoOpenEnabled ? "1" : "0", for: Keys.quickEntryAutoOpenEnabled)
                try deleteValue(for: Keys.temporaryStreakDays)
            }
        } catch {
            assertionFailure("Failed to save app settings: \(error)")
        }
    }

    func getValue(for key: String) -> String? {
        loadValues()[key]
    }

    func saveValue(_ value: String?, for key: String) {
        do {
            if let value {
                try upsertValue(value, for: key)
            } else {
                try deleteValue(for: key)
            }
        } catch {
            assertionFailure("Failed to save app setting value: \(error)")
        }
    }

    private func ensureDefaultsIfNeeded() {
        let existingValues = loadValues()
        guard existingValues.isEmpty else { return }
        save(defaultSettings)
    }

    private func loadValues() -> [String: String] {
        do {
            return try database.withStatement("SELECT key, value FROM app_settings;") { statement in
                var values: [String: String] = [:]

                while sqlite3_step(statement) == SQLITE_ROW {
                    let key = stringValue(statement, index: 0)
                    let value = stringValue(statement, index: 1)
                    values[key] = value
                }

                return values
            }
        } catch {
            assertionFailure("Failed to load app settings: \(error)")
            return [:]
        }
    }

    private func upsertValue(_ value: String, for key: String) throws {
        try database.withStatement(
            """
            INSERT OR REPLACE INTO app_settings (key, value)
            VALUES (?, ?);
            """
        ) { statement in
            try database.bind(text: key, at: 1, in: statement)
            try database.bind(text: value, at: 2, in: statement)

            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw SQLiteDatabase.DatabaseError.stepFailed("Failed to save setting")
            }
        }
    }

    private func deleteValue(for key: String) throws {
        try database.withStatement("DELETE FROM app_settings WHERE key = ?;") { statement in
            try database.bind(text: key, at: 1, in: statement)
            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw SQLiteDatabase.DatabaseError.stepFailed("Failed to delete setting")
            }
        }
    }

    private func boolValue(for key: String, values: [String: String], defaultValue: Bool) -> Bool {
        guard let rawValue = values[key] else { return defaultValue }
        return rawValue == "1"
    }

    private func currenciesValue(for key: String, values: [String: String], defaultValue: [String]) -> [String] {
        guard let rawValue = values[key], rawValue.isEmpty == false else { return defaultValue }

        let currencies = rawValue
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.isEmpty == false }

        return currencies.isEmpty ? defaultValue : currencies
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32) -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: rawValue)
    }
}

private enum Keys {
    static let appLanguage = "app.language"
    static let appThemeMode = "app.themeMode"
    static let homeStreakStyle = "home.streakStyle"
    static let adminMode = "debug.adminMode"
    static let mockData = "debug.mockData"
    static let temporaryStreakDays = "debug.temporaryStreakDays"
    static let activeCurrencies = "app.activeCurrencies"
    static let keepsCategoryPickerExpanded = "home.keepsCategoryPickerExpanded"
    static let accountsEnabled = "accounts.enabled"
    static let quickEntryAutoOpenEnabled = "home.quickEntryAutoOpenEnabled"
}
