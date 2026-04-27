import Foundation
import SQLite3

final class SQLiteUserProfileRepository: UserProfileRepository {
    private let database: SQLiteDatabase
    private let defaultUserProfile: UserProfile

    init(database: SQLiteDatabase, defaultUserProfile: UserProfile) {
        self.database = database
        self.defaultUserProfile = defaultUserProfile
        ensureDefaultIfNeeded()
    }

    func get() -> UserProfile {
        do {
            return try database.withStatement(
                """
                SELECT id, created_at, updated_at, language, timezone_identifier, base_currency, onboarding_completed, reminders_enabled
                FROM user_profile
                LIMIT 1;
                """
            ) { statement in
                guard sqlite3_step(statement) == SQLITE_ROW else {
                    return defaultUserProfile
                }

                return UserProfile(
                    id: UUID(uuidString: stringValue(statement, index: 0)) ?? defaultUserProfile.id,
                    createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 1)),
                    updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 2)),
                    language: stringValue(statement, index: 3),
                    timezoneIdentifier: stringValue(statement, index: 4),
                    baseCurrency: stringValue(statement, index: 5),
                    onboardingCompleted: sqlite3_column_int(statement, 6) == 1,
                    remindersEnabled: sqlite3_column_int(statement, 7) == 1
                )
            }
        } catch {
            assertionFailure("Failed to load user profile: \(error)")
            return defaultUserProfile
        }
    }

    func save(_ userProfile: UserProfile) {
        do {
            try database.withStatement(
                """
                INSERT OR REPLACE INTO user_profile (
                    id, created_at, updated_at, language, timezone_identifier, base_currency, onboarding_completed, reminders_enabled
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                """
            ) { statement in
                try database.bind(text: userProfile.id.uuidString, at: 1, in: statement)
                try database.bind(double: userProfile.createdAt.timeIntervalSince1970, at: 2, in: statement)
                try database.bind(double: userProfile.updatedAt.timeIntervalSince1970, at: 3, in: statement)
                try database.bind(text: userProfile.language, at: 4, in: statement)
                try database.bind(text: userProfile.timezoneIdentifier, at: 5, in: statement)
                try database.bind(text: userProfile.baseCurrency, at: 6, in: statement)
                try database.bind(int: userProfile.onboardingCompleted ? 1 : 0, at: 7, in: statement)
                try database.bind(int: userProfile.remindersEnabled ? 1 : 0, at: 8, in: statement)

                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw SQLiteDatabase.DatabaseError.stepFailed("Failed to save user profile")
                }
            }
        } catch {
            assertionFailure("Failed to save user profile: \(error)")
        }
    }

    private func ensureDefaultIfNeeded() {
        let existingUser = get()
        guard existingUser == defaultUserProfile else { return }

        do {
            let count = try database.withStatement("SELECT COUNT(*) FROM user_profile;") { statement in
                guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
                return Int(sqlite3_column_int(statement, 0))
            }

            if count == 0 {
                save(defaultUserProfile)
            }
        } catch {
            assertionFailure("Failed to bootstrap user profile: \(error)")
        }
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32) -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: rawValue)
    }
}
