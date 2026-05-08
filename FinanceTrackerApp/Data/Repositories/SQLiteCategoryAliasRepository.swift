import Foundation
import SQLite3

final class SQLiteCategoryAliasRepository: CategoryAliasRepository {
    private let database: SQLiteDatabase

    init(database: SQLiteDatabase) {
        self.database = database
    }

    func getAll() -> [CategoryAlias] {
        do {
            return try database.withStatement(
                """
                SELECT id, phrase, category_id
                FROM category_aliases
                ORDER BY phrase ASC;
                """
            ) { statement in
                var aliases: [CategoryAlias] = []

                while sqlite3_step(statement) == SQLITE_ROW {
                    aliases.append(
                        CategoryAlias(
                            id: UUID(uuidString: stringValue(statement, index: 0)) ?? UUID(),
                            phrase: stringValue(statement, index: 1),
                            categoryID: UUID(uuidString: stringValue(statement, index: 2)) ?? UUID()
                        )
                    )
                }

                return aliases
            }
        } catch {
            assertionFailure("Failed to load category aliases: \(error)")
            return []
        }
    }

    func save(_ alias: CategoryAlias) {
        let safeAlias = CategoryAlias(
            id: alias.id,
            phrase: alias.phrase,
            categoryID: alias.categoryID
        )
        let normalizedPhrase = safeAlias.phrase.normalizedAliasPhrase()

        do {
            guard try canSaveAlias(normalizedPhrase: normalizedPhrase) else { return }

            try database.withStatement(
                """
                INSERT OR REPLACE INTO category_aliases (id, phrase, normalized_phrase, category_id)
                VALUES (?, ?, ?, ?);
                """
            ) { statement in
                try database.bind(text: safeAlias.id.uuidString, at: 1, in: statement)
                try database.bind(text: safeAlias.phrase, at: 2, in: statement)
                try database.bind(text: normalizedPhrase, at: 3, in: statement)
                try database.bind(text: safeAlias.categoryID.uuidString, at: 4, in: statement)

                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw SQLiteDatabase.DatabaseError.stepFailed("Failed to save alias")
                }
            }
        } catch {
            assertionFailure("Failed to save category alias: \(error)")
        }
    }

    private func canSaveAlias(normalizedPhrase: String) throws -> Bool {
        try database.withStatement(
            """
            SELECT
                EXISTS(SELECT 1 FROM category_aliases WHERE normalized_phrase = ?),
                COUNT(*)
            FROM category_aliases;
            """
        ) { statement in
            try database.bind(text: normalizedPhrase, at: 1, in: statement)

            guard sqlite3_step(statement) == SQLITE_ROW else { return false }
            let alreadyExists = sqlite3_column_int(statement, 0) == 1
            let aliasCount = Int(sqlite3_column_int(statement, 1))
            return alreadyExists || aliasCount < CategoryAlias.maxAliases
        }
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32) -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: rawValue)
    }
}
