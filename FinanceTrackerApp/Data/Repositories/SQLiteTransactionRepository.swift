import Foundation
import SQLite3

final class SQLiteTransactionRepository: TransactionRepository {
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
                SELECT id, type, amount, currency_code, category_id, category_name, category_icon, category_color_hex, note, created_at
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
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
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
                UPDATE transactions
                SET type = ?,
                    amount = ?,
                    currency_code = ?,
                    category_id = ?,
                    category_name = ?,
                    category_icon = ?,
                    category_color_hex = ?,
                    note = ?,
                    created_at = ?
                WHERE id = ?;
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
            try database.withStatement("DELETE FROM transactions WHERE id = ?;") { statement in
                try database.bind(text: id.uuidString, at: 1, in: statement)
                try database.stepDone(statement, message: "Failed to delete transaction")
            }
        } catch {
            assertionFailure("Failed to delete transaction: \(error)")
        }
    }

    func getLatest(limit: Int) -> [Transaction] {
        Array(getAll().prefix(limit))
    }

    func getTodayTransactions() -> [Transaction] {
        getAll().filter { calendar.isDateInToday($0.createdAt) }
    }

    func replaceAll(with transactions: [Transaction]) {
        do {
            try database.inTransaction {
                try database.execute("DELETE FROM transactions;")

                for transaction in transactions {
                    try database.withStatement(
                        """
                        INSERT INTO transactions (
                            id, type, amount, currency_code, category_id, category_name, category_icon, category_color_hex, note, created_at, client_idempotency_key
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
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

    private func insert(_ transaction: Transaction) throws {
        try database.withStatement(
            """
            INSERT INTO transactions (
                id, type, amount, currency_code, category_id, category_name, category_icon, category_color_hex, note, created_at, client_idempotency_key
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            try bind(transaction: transaction, to: statement)
            try database.stepDone(statement, message: "Failed to add transaction")
        }
    }

    private func bind(transaction: Transaction, to statement: OpaquePointer?) throws {
        try database.bind(text: transaction.id.uuidString, at: 1, in: statement)
        try database.bind(text: transaction.type.rawValue, at: 2, in: statement)
        try database.bind(text: NSDecimalNumber(decimal: transaction.amount).stringValue, at: 3, in: statement)
        try database.bind(text: transaction.currencyCode, at: 4, in: statement)
        try database.bind(text: transaction.category.id.uuidString, at: 5, in: statement)
        try database.bind(text: transaction.category.name, at: 6, in: statement)
        try database.bind(text: transaction.category.icon, at: 7, in: statement)
        try database.bind(text: transaction.category.colorHex, at: 8, in: statement)
        try database.bind(text: transaction.note, at: 9, in: statement)
        try database.bind(double: transaction.createdAt.timeIntervalSince1970, at: 10, in: statement)
        try database.bind(text: transaction.id.uuidString, at: 11, in: statement)
    }

    private func bindUpdate(transaction: Transaction, to statement: OpaquePointer?) throws {
        try database.bind(text: transaction.type.rawValue, at: 1, in: statement)
        try database.bind(text: NSDecimalNumber(decimal: transaction.amount).stringValue, at: 2, in: statement)
        try database.bind(text: transaction.currencyCode, at: 3, in: statement)
        try database.bind(text: transaction.category.id.uuidString, at: 4, in: statement)
        try database.bind(text: transaction.category.name, at: 5, in: statement)
        try database.bind(text: transaction.category.icon, at: 6, in: statement)
        try database.bind(text: transaction.category.colorHex, at: 7, in: statement)
        try database.bind(text: transaction.note, at: 8, in: statement)
        try database.bind(double: transaction.createdAt.timeIntervalSince1970, at: 9, in: statement)
        try database.bind(text: transaction.id.uuidString, at: 10, in: statement)
    }

    private func makeTransaction(from statement: OpaquePointer?) -> Transaction {
        let category = Category(
            id: UUID(uuidString: stringValue(statement, index: 4)) ?? UUID(),
            name: stringValue(statement, index: 5),
            icon: stringValue(statement, index: 6),
            colorHex: stringValue(statement, index: 7, fallback: "#2A9D8F")
        )

        return Transaction(
            id: UUID(uuidString: stringValue(statement, index: 0)) ?? UUID(),
            type: TransactionType(rawValue: stringValue(statement, index: 1)) ?? .expense,
            amount: Decimal(string: stringValue(statement, index: 2)) ?? 0,
            currencyCode: stringValue(statement, index: 3, fallback: "USD"),
            category: category,
            note: stringValue(statement, index: 8),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 9))
        )
    }

    private func stringValue(_ statement: OpaquePointer?, index: Int32, fallback: String = "") -> String {
        guard let rawValue = sqlite3_column_text(statement, index) else { return fallback }
        return String(cString: rawValue)
    }
}
