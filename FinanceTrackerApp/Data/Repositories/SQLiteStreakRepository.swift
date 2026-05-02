import Foundation
import SQLite3

final class SQLiteStreakRepository: StreakRepository {
    private let database: SQLiteDatabase
    private let fallbackStreak: Streak

    init(database: SQLiteDatabase, fallbackStreak: Streak = Streak()) {
        self.database = database
        self.fallbackStreak = fallbackStreak
    }

    func get() -> Streak {
        do {
            return try database.withStatement(
                """
                SELECT current_count, last_activity_date, picture_level, picture_active_day_keys
                FROM streak_state
                WHERE id = 1
                LIMIT 1;
                """
            ) { statement in
                guard sqlite3_step(statement) == SQLITE_ROW else {
                    return fallbackStreak
                }

                let currentCount = Int(sqlite3_column_int(statement, 0))
                let lastActivityDate: Date?
                if sqlite3_column_type(statement, 1) == SQLITE_NULL {
                    lastActivityDate = nil
                } else {
                    lastActivityDate = Date(timeIntervalSince1970: sqlite3_column_double(statement, 1))
                }
                let pictureLevel = Int(sqlite3_column_int(statement, 2))
                let pictureActiveDayKeys: Set<String>
                if let rawValue = sqlite3_column_text(statement, 3) {
                    pictureActiveDayKeys = Set(
                        String(cString: rawValue)
                            .split(separator: ",")
                            .map(String.init)
                    )
                } else {
                    pictureActiveDayKeys = []
                }

                return Streak(
                    currentCount: currentCount,
                    lastActivityDate: lastActivityDate,
                    pictureLevel: pictureLevel,
                    pictureActiveDayKeys: pictureActiveDayKeys
                )
            }
        } catch {
            assertionFailure("Failed to load streak: \(error)")
            return fallbackStreak
        }
    }

    func save(_ streak: Streak) {
        do {
            try database.withStatement(
                """
                INSERT OR REPLACE INTO streak_state (id, current_count, last_activity_date, picture_level, picture_active_day_keys)
                VALUES (1, ?, ?, ?, ?);
                """
            ) { statement in
                try database.bind(int: Int32(streak.currentCount), at: 1, in: statement)

                if let lastActivityDate = streak.lastActivityDate {
                    try database.bind(double: lastActivityDate.timeIntervalSince1970, at: 2, in: statement)
                } else {
                    try database.bind(optionalText: nil, at: 2, in: statement)
                }
                try database.bind(int: Int32(streak.pictureLevel), at: 3, in: statement)
                let pictureActiveDayKeys = streak.pictureActiveDayKeys.sorted().joined(separator: ",")
                try database.bind(text: pictureActiveDayKeys, at: 4, in: statement)

                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw SQLiteDatabase.DatabaseError.stepFailed("Failed to save streak")
                }
            }
        } catch {
            assertionFailure("Failed to save streak: \(error)")
        }
    }
}
