import Foundation
import SQLite3

final class SQLiteCategoryRepository: CategoryRepository {
    private let database: SQLiteDatabase

    init(database: SQLiteDatabase, seedCategories: [Category]) {
        self.database = database
        bootstrapIfNeeded(with: seedCategories)
    }

    func getAll() -> [Category] {
        do {
            return try database.withStatement(
                """
                SELECT id, name, icon, color_hex
                FROM categories
                ORDER BY name ASC;
                """
            ) { statement in
                var categories: [Category] = []

                while sqlite3_step(statement) == SQLITE_ROW {
                    categories.append(
                        Category(
                            id: UUID(uuidString: stringValue(statement, index: 0)) ?? UUID(),
                            name: stringValue(statement, index: 1),
                            icon: stringValue(statement, index: 2),
                            colorHex: stringValue(statement, index: 3, fallback: "#2A9D8F")
                        )
                    )
                }

                return categories
            }
        } catch {
            assertionFailure("Failed to load categories: \(error)")
            return []
        }
    }

    func add(_ category: Category) {
        do {
            try database.withStatement(
                """
                INSERT OR REPLACE INTO categories (id, name, icon, color_hex)
                VALUES (?, ?, ?, ?);
                """
            ) { statement in
                try bind(category: category, to: statement)
                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw SQLiteDatabase.DatabaseError.stepFailed("Failed to add category")
                }
            }
        } catch {
            assertionFailure("Failed to add category: \(error)")
        }
    }

    func update(_ category: Category) {
        add(category)
    }

    func delete(id: UUID) {
        do {
            try database.withStatement(
                """
                DELETE FROM categories
                WHERE id = ?;
                """
            ) { statement in
                try database.bind(text: id.uuidString, at: 1, in: statement)
                guard sqlite3_step(statement) == SQLITE_DONE else {
                    throw SQLiteDatabase.DatabaseError.stepFailed("Failed to delete category")
                }
            }
        } catch {
            assertionFailure("Failed to delete category: \(error)")
        }
    }

    func replaceAll(with categories: [Category]) {
        do {
            try database.inTransaction {
                try database.execute("DELETE FROM categories;")

                for category in categories {
                    try database.withStatement(
                        """
                        INSERT OR REPLACE INTO categories (id, name, icon, color_hex)
                        VALUES (?, ?, ?, ?);
                        """
                    ) { statement in
                        try bind(category: category, to: statement)
                        guard sqlite3_step(statement) == SQLITE_DONE else {
                            throw SQLiteDatabase.DatabaseError.stepFailed("Failed to save category")
                        }
                    }
                }
            }
        } catch {
            assertionFailure("Failed to replace categories: \(error)")
        }
    }

    private func bootstrapIfNeeded(with seedCategories: [Category]) {
        guard getAll().isEmpty else { return }
        replaceAll(with: seedCategories)
    }

    private func bind(category: Category, to statement: OpaquePointer?) throws {
        try database.bind(text: category.id.uuidString, at: 1, in: statement)
        try database.bind(text: category.name, at: 2, in: statement)
        try database.bind(text: category.icon, at: 3, in: statement)
        try database.bind(text: category.colorHex, at: 4, in: statement)
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32, fallback: String = "") -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return fallback }
        return String(cString: rawValue)
    }
}
