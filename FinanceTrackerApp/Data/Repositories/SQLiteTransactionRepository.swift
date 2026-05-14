import Foundation
import SQLite3

final class SQLiteTransactionRepository: TransactionRepository {
    // NOTE: grouping by localtime day; may need UTC normalization later.
    private static let historyDayExpression = "strftime('%Y-%m-%d', created_at, 'unixepoch', 'localtime')"

    private let database: SQLiteDatabase
    private let calendar: Calendar

    init(database: SQLiteDatabase, calendar: Calendar = .current) {
        self.database = database
        self.calendar = calendar
    }

    func getAll() -> [Transaction] {
        do {
            return try database.withStatement(
                """
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                ORDER BY created_at DESC;
                """
            ) { statement in
                var transactions: [Transaction] = []

                while sqlite3_step(statement) == SQLITE_ROW {
                    transactions.append(makeTransaction(from: statement))
                }

                return transactions
            }
        } catch {
            assertionFailure("Failed to load transactions: \(error)")
            return []
        }
    }

    @discardableResult
    func add(_ transaction: Transaction) -> Transaction {
        do {
            try insert(transaction)
            return transaction
        } catch {
            let fallbackTransaction = Transaction(
                userId: transaction.userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: transaction.accountID,
                category: transaction.category,
                note: transaction.note,
                createdAt: transaction.createdAt
            )

            do {
                try insert(fallbackTransaction)
                return fallbackTransaction
            } catch {
                debugPrint("Failed to add transaction: \(error)")
                return transaction
            }
        }
    }

    func update(_ transaction: Transaction) {
        do {
            try database.withStatement(
                """
                INSERT OR REPLACE INTO transactions (
                    id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                    client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """
            ) { statement in
                try bindUpdate(transaction: transaction, to: statement)
                try database.stepDone(statement, message: "Failed to update transaction")
            }
        } catch {
            assertionFailure("Failed to update transaction: \(error)")
        }
    }

    func delete(id: UUID) {
        do {
            try database.withStatement("UPDATE transactions SET deleted_at = COALESCE(deleted_at, ?), sync_status = ? WHERE id = ?;") { statement in
                try database.bind(double: Date().timeIntervalSince1970, at: 1, in: statement)
                try database.bind(text: TransactionSyncStatus.pending.rawValue, at: 2, in: statement)
                try database.bind(text: id.uuidString, at: 3, in: statement)
                try database.stepDone(statement, message: "Failed to delete transaction")
            }
        } catch {
            assertionFailure("Failed to delete transaction: \(error)")
        }
    }

    func getLatest(limit: Int) -> [Transaction] {
        do {
            return try database.withStatement(
                """
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                WHERE deleted_at IS NULL
                ORDER BY created_at DESC
                LIMIT ?;
                """
            ) { statement in
                try database.bind(int: Int32(limit), at: 1, in: statement)
                return makeTransactions(from: statement)
            }
        } catch {
            assertionFailure("Failed to load latest transactions: \(error)")
            return []
        }
    }

    func getTodayTransactions() -> [Transaction] {
        let startOfToday = calendar.startOfDay(for: Date())
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? Date()

        do {
            return try database.withStatement(
                """
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                WHERE deleted_at IS NULL
                    AND created_at >= ?
                    AND created_at < ?
                ORDER BY created_at DESC;
                """
            ) { statement in
                try database.bind(double: startOfToday.timeIntervalSince1970, at: 1, in: statement)
                try database.bind(double: startOfTomorrow.timeIntervalSince1970, at: 2, in: statement)
                return makeTransactions(from: statement)
            }
        } catch {
            assertionFailure("Failed to load today's transactions: \(error)")
            return []
        }
    }

    func getRecentActiveHistoryTransactions(dayLimit: Int) -> [Transaction] {
        let cappedDayLimit = min(dayLimit, 50)
        guard cappedDayLimit > 0 else { return [] }

        do {
            return try database.withStatement(
                """
                WITH recent_days AS (
                    SELECT DISTINCT \(Self.historyDayExpression) AS day
                    FROM transactions
                    WHERE deleted_at IS NULL
                    ORDER BY day DESC
                    LIMIT ?
                )
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                WHERE deleted_at IS NULL
                    AND \(Self.historyDayExpression) IN (SELECT day FROM recent_days)
                ORDER BY created_at DESC, id DESC;
                """
            ) { statement in
                try database.bind(int: Int32(cappedDayLimit), at: 1, in: statement)
                return makeTransactions(from: statement)
            }
        } catch {
            assertionFailure("Failed to load history transactions: \(error)")
            return []
        }
    }

    func getActiveHistoryTransactions(monthContaining date: Date) -> [Transaction] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: date)
        else {
            return []
        }

        do {
            return try database.withStatement(
                """
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                WHERE deleted_at IS NULL
                    AND created_at >= ?
                    AND created_at < ?
                ORDER BY created_at DESC, id DESC;
                """
            ) { statement in
                try database.bind(double: monthInterval.start.timeIntervalSince1970, at: 1, in: statement)
                try database.bind(double: monthInterval.end.timeIntervalSince1970, at: 2, in: statement)
                return makeTransactions(from: statement)
            }
        } catch {
            assertionFailure("Failed to load month history transactions: \(error)")
            return []
        }
    }

    func getActiveHistoryMonths() -> [Date] {
        do {
            return try database.withStatement(
                """
                SELECT MAX(created_at)
                FROM transactions
                WHERE deleted_at IS NULL
                GROUP BY strftime('%Y-%m', created_at, 'unixepoch', 'localtime')
                ORDER BY MAX(created_at) DESC;
                """
            ) { statement in
                var monthStarts: [Date] = []

                while sqlite3_step(statement) == SQLITE_ROW {
                    let date = Date(timeIntervalSince1970: sqlite3_column_double(statement, 0))
                    guard let monthStart = calendar.dateInterval(of: .month, for: date)?.start else { continue }
                    monthStarts.append(monthStart)
                }

                return monthStarts
            }
        } catch {
            assertionFailure("Failed to load history months: \(error)")
            return []
        }
    }

    func replaceAll(with transactions: [Transaction]) {
        do {
            try database.inTransaction {
                try database.execute("DELETE FROM transactions;")

                for transaction in transactions {
                    try database.withStatement(
                        """
                        INSERT OR REPLACE INTO transactions (
                            id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                            client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                        """
                    ) { statement in
                        try bind(transaction: transaction, to: statement)
                        try database.stepDone(statement, message: "Failed to replace transactions")
                    }
                }
            }
        } catch {
            assertionFailure("Failed to replace transactions: \(error)")
        }
    }

    func getTransactionsNeedingSync() -> [Transaction] {
        do {
            return try database.withStatement(
                """
                SELECT id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                       client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
                FROM transactions
                WHERE sync_status != ?
                ORDER BY created_at ASC;
                """
            ) { statement in
                try database.bind(text: TransactionSyncStatus.synced.rawValue, at: 1, in: statement)
                return makeTransactions(from: statement)
            }
        } catch {
            assertionFailure("Failed to load sync transactions: \(error)")
            return []
        }
    }

    func syncStatusCount(_ status: TransactionSyncStatus) -> Int {
        do {
            return try database.withStatement(
                """
                SELECT COUNT(*)
                FROM transactions
                WHERE sync_status = ?;
                """
            ) { statement in
                try database.bind(text: status.rawValue, at: 1, in: statement)
                guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
                return Int(sqlite3_column_int(statement, 0))
            }
        } catch {
            assertionFailure("Failed to count sync transactions: \(error)")
            return 0
        }
    }

    func assignGuestTransactions(to userId: UUID) {
        do {
            try database.withStatement(
                """
                UPDATE transactions
                SET user_id = ?
                WHERE user_id IS NULL;
                """
            ) { statement in
                try database.bind(text: userId.uuidString, at: 1, in: statement)
                try database.stepDone(statement, message: "Failed to assign guest transactions")
            }
        } catch {
            assertionFailure("Failed to assign guest transactions: \(error)")
        }
    }

    func markSynced(id: UUID) {
        do {
            try database.withStatement(
                """
                UPDATE transactions
                SET sync_status = ?, retry_count = 0, next_retry_at = NULL
                WHERE id = ?;
                """
            ) { statement in
                try database.bind(text: TransactionSyncStatus.synced.rawValue, at: 1, in: statement)
                try database.bind(text: id.uuidString, at: 2, in: statement)
                try database.stepDone(statement, message: "Failed to mark transaction synced")
            }
        } catch {
            assertionFailure("Failed to mark transaction synced: \(error)")
        }
    }

    func markFailed(id: UUID, nextRetryAt: Date?) {
        do {
            try database.withStatement(
                """
                UPDATE transactions
                SET sync_status = ?, retry_count = retry_count + 1, next_retry_at = ?
                WHERE id = ?;
                """
            ) { statement in
                try database.bind(text: TransactionSyncStatus.failed.rawValue, at: 1, in: statement)
                try database.bind(optionalDouble: nextRetryAt?.timeIntervalSince1970, at: 2, in: statement)
                try database.bind(text: id.uuidString, at: 3, in: statement)
                try database.stepDone(statement, message: "Failed to mark transaction failed")
            }
        } catch {
            assertionFailure("Failed to mark transaction failed: \(error)")
        }
    }

    private func insert(_ transaction: Transaction) throws {
        try database.withStatement(
            """
            INSERT INTO transactions (
                id, user_id, type, amount, currency_code, account_id, category_id, category_name, category_icon, category_color_hex, note, created_at,
                client_idempotency_key, sync_status, retry_count, next_retry_at, deleted_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            try bind(transaction: transaction, to: statement)
            try database.stepDone(statement, message: "Failed to add transaction")
        }
    }

    private func bind(transaction: Transaction, to statement: OpaquePointer?) throws {
        try database.bind(text: transaction.id.uuidString, at: 1, in: statement)
        try database.bind(optionalText: transaction.userId?.uuidString, at: 2, in: statement)
        try database.bind(text: transaction.type.rawValue, at: 3, in: statement)
        try database.bind(text: NSDecimalNumber(decimal: transaction.amount).stringValue, at: 4, in: statement)
        try database.bind(text: transaction.currencyCode, at: 5, in: statement)
        try database.bind(text: transaction.accountID, at: 6, in: statement)
        try database.bind(text: transaction.category.id.uuidString, at: 7, in: statement)
        try database.bind(text: transaction.category.name, at: 8, in: statement)
        try database.bind(text: transaction.category.icon, at: 9, in: statement)
        try database.bind(text: transaction.category.colorHex, at: 10, in: statement)
        try database.bind(text: transaction.note, at: 11, in: statement)
        try database.bind(double: transaction.createdAt.timeIntervalSince1970, at: 12, in: statement)
        try database.bind(text: transaction.clientIdempotencyKey, at: 13, in: statement)
        try database.bind(text: transaction.syncStatus.rawValue, at: 14, in: statement)
        try database.bind(int: Int32(transaction.retryCount), at: 15, in: statement)
        try database.bind(optionalDouble: transaction.nextRetryAt?.timeIntervalSince1970, at: 16, in: statement)
        try database.bind(optionalDouble: transaction.deletedAt?.timeIntervalSince1970, at: 17, in: statement)
    }

    private func bindUpdate(transaction: Transaction, to statement: OpaquePointer?) throws {
        try bind(transaction: transaction, to: statement)
    }

    private func makeTransaction(from statement: OpaquePointer?) -> Transaction {
        let category = Category(
            id: UUID(uuidString: stringValue(statement, index: 6)) ?? UUID(),
            name: stringValue(statement, index: 7),
            icon: stringValue(statement, index: 8),
            colorHex: stringValue(statement, index: 9, fallback: "#2A9D8F")
        )

        return Transaction(
            id: UUID(uuidString: stringValue(statement, index: 0)) ?? UUID(),
            userId: optionalUUIDValue(statement, index: 1),
            type: TransactionType(rawValue: stringValue(statement, index: 2)) ?? .expense,
            amount: Decimal(string: stringValue(statement, index: 3)) ?? 0,
            currencyCode: stringValue(statement, index: 4, fallback: "USD"),
            accountID: stringValue(statement, index: 5, fallback: Account.mainID),
            category: category,
            note: stringValue(statement, index: 10),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 11)),
            clientIdempotencyKey: stringValue(statement, index: 12),
            syncStatus: TransactionSyncStatus(rawValue: stringValue(statement, index: 13)) ?? .pending,
            retryCount: Int(sqlite3_column_int(statement, 14)),
            nextRetryAt: optionalDateValue(statement, index: 15),
            deletedAt: optionalDateValue(statement, index: 16)
        )
    }

    private func makeTransactions(from statement: OpaquePointer?) -> [Transaction] {
        var transactions: [Transaction] = []

        while sqlite3_step(statement) == SQLITE_ROW {
            transactions.append(makeTransaction(from: statement))
        }

        return transactions
    }

    private func optionalDateValue(_ statement: OpaquePointer?, index: Int32) -> Date? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return Date(timeIntervalSince1970: sqlite3_column_double(statement, index))
    }

    private func optionalUUIDValue(_ statement: OpaquePointer?, index: Int32) -> UUID? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return UUID(uuidString: stringValue(statement, index: index))
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32, fallback: String = "") -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return fallback }
        return String(cString: rawValue)
    }
}
