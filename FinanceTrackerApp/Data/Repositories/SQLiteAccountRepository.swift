import Foundation
import SQLite3

final class SQLiteAccountRepository: AccountRepository {
    private let database: SQLiteDatabase

    init(database: SQLiteDatabase) {
        self.database = database
    }

    func getAll() -> [Account] {
        do {
            return try database.withStatement(
                """
                SELECT id, code, name, sort_order, is_system, is_active, created_at, updated_at, deleted_at
                FROM accounts
                WHERE deleted_at IS NULL
                ORDER BY sort_order ASC;
                """
            ) { statement in
                var accounts: [Account] = []

                while sqlite3_step(statement) == SQLITE_ROW {
                    accounts.append(makeAccount(from: statement))
                }

                return accounts
            }
        } catch {
            assertionFailure("Failed to load accounts: \(error)")
            return Account.systemAccounts
        }
    }

    func update(_ account: Account) {
        do {
            try database.withStatement(
                """
                UPDATE accounts
                SET name = ?,
                    is_active = ?,
                    updated_at = ?
                WHERE id = ?;
                """
            ) { statement in
                try database.bind(text: account.name, at: 1, in: statement)
                try database.bind(int: Int32(account.isActive ? 1 : 0), at: 2, in: statement)
                try database.bind(int: Int32(Date().timeIntervalSince1970), at: 3, in: statement)
                try database.bind(text: account.id, at: 4, in: statement)
                try database.stepDone(statement, message: "Failed to update account")
            }
        } catch {
            assertionFailure("Failed to update account: \(error)")
        }
    }

    func insert(_ account: Account) {
        do {
            try database.withStatement(
                """
                INSERT INTO accounts (
                    id, code, name, sort_order, is_system, is_active, created_at, updated_at, deleted_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL);
                """
            ) { statement in
                try database.bind(text: account.id, at: 1, in: statement)
                try database.bind(text: account.code, at: 2, in: statement)
                try database.bind(text: account.name, at: 3, in: statement)
                try database.bind(int: Int32(account.sortOrder), at: 4, in: statement)
                try database.bind(int: Int32(account.isSystem ? 1 : 0), at: 5, in: statement)
                try database.bind(int: Int32(account.isActive ? 1 : 0), at: 6, in: statement)
                try database.bind(int: Int32(account.createdAt.timeIntervalSince1970), at: 7, in: statement)
                try database.bind(int: Int32(account.updatedAt.timeIntervalSince1970), at: 8, in: statement)
                try database.stepDone(statement, message: "Failed to insert account")
            }
        } catch {
            assertionFailure("Failed to insert account: \(error)")
        }
    }

    func delete(id: String) {
        do {
            try database.withStatement(
                """
                UPDATE accounts
                SET is_active = 0,
                    deleted_at = COALESCE(deleted_at, ?),
                    updated_at = ?
                WHERE id = ?;
                """
            ) { statement in
                let now = Date().timeIntervalSince1970
                try database.bind(double: now, at: 1, in: statement)
                try database.bind(double: now, at: 2, in: statement)
                try database.bind(text: id, at: 3, in: statement)
                try database.stepDone(statement, message: "Failed to delete account")
            }
        } catch {
            assertionFailure("Failed to delete account: \(error)")
        }
    }

    private func makeAccount(from statement: OpaquePointer?) -> Account {
        Account(
            id: stringValue(statement, index: 0),
            code: stringValue(statement, index: 1),
            name: stringValue(statement, index: 2),
            sortOrder: Int(sqlite3_column_int(statement, 3)),
            isSystem: sqlite3_column_int(statement, 4) != 0,
            isActive: sqlite3_column_int(statement, 5) != 0,
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 6)),
            updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 7)),
            deletedAt: optionalDateValue(statement, index: 8)
        )
    }

    private func optionalDateValue(_ statement: OpaquePointer?, index: Int32) -> Date? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return Date(timeIntervalSince1970: sqlite3_column_double(statement, index))
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32, fallback: String = "") -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return fallback }
        return String(cString: rawValue)
    }
}
