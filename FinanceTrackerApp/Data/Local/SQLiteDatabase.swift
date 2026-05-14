import Foundation
import SQLite3

final class SQLiteDatabase {
    private enum SchemaVersion {
        static let current = 14
    }

    enum DatabaseError: Error {
        case openFailed(String)
        case prepareFailed(String)
        case stepFailed(String)
        case bindFailed(String)
        case transactionFailed(String)
    }

    private let url: URL
    private let accessQueue = DispatchQueue(label: "FinanceTrackerApp.SQLiteDatabase")
    private let queueKey = DispatchSpecificKey<UInt8>()
    private let queueContext: UInt8 = 1
    private var handle: OpaquePointer?

    init(url: URL) throws {
        self.url = url
        accessQueue.setSpecific(key: queueKey, value: queueContext)
        try open()
        try migrate()
    }

    deinit {
        accessQueue.sync {
            sqlite3_close(handle)
        } as Void
    }

    static func liveURL(fileManager: FileManager = .default) throws -> URL {
        let supportDirectory = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = supportDirectory.appendingPathComponent("FinanceTrackerApp", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("FinanceTracker.sqlite")
    }

    func execute(_ sql: String) throws {
        try withLockedAccess {
            guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else {
                throw DatabaseError.stepFailed(lastErrorMessage())
            }
        }
    }

    func withStatement<T>(_ sql: String, _ body: (OpaquePointer?) throws -> T) throws -> T {
        try withLockedAccess {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
                throw DatabaseError.prepareFailed(lastErrorMessage())
            }

            defer {
                sqlite3_finalize(statement)
            }

            return try body(statement)
        }
    }

    func stepDone(_ statement: OpaquePointer?, message: String) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw DatabaseError.stepFailed("\(message): \(lastErrorMessage())")
        }
    }

    func inTransaction(_ body: () throws -> Void) throws {
        do {
            try execute("BEGIN IMMEDIATE TRANSACTION;")
            try body()
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw DatabaseError.transactionFailed(String(describing: error))
        }
    }

    func bind(text: String, at index: Int32, in statement: OpaquePointer?) throws {
        guard sqlite3_bind_text(statement, index, text, -1, sqliteTransient) == SQLITE_OK else {
            throw DatabaseError.bindFailed(lastErrorMessage())
        }
    }

    func bind(optionalText: String?, at index: Int32, in statement: OpaquePointer?) throws {
        if let optionalText {
            try bind(text: optionalText, at: index, in: statement)
        } else {
            guard sqlite3_bind_null(statement, index) == SQLITE_OK else {
                throw DatabaseError.bindFailed(lastErrorMessage())
            }
        }
    }

    func bind(double: Double, at index: Int32, in statement: OpaquePointer?) throws {
        guard sqlite3_bind_double(statement, index, double) == SQLITE_OK else {
            throw DatabaseError.bindFailed(lastErrorMessage())
        }
    }

    func bind(optionalDouble: Double?, at index: Int32, in statement: OpaquePointer?) throws {
        if let optionalDouble {
            try bind(double: optionalDouble, at: index, in: statement)
        } else {
            guard sqlite3_bind_null(statement, index) == SQLITE_OK else {
                throw DatabaseError.bindFailed(lastErrorMessage())
            }
        }
    }

    func bind(int: Int32, at index: Int32, in statement: OpaquePointer?) throws {
        guard sqlite3_bind_int(statement, index, int) == SQLITE_OK else {
            throw DatabaseError.bindFailed(lastErrorMessage())
        }
    }

    private func open() throws {
        try withLockedAccess {
            let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
            guard sqlite3_open_v2(url.path, &handle, flags, nil) == SQLITE_OK else {
                throw DatabaseError.openFailed(lastErrorMessage())
            }
        }
    }

    private func migrate() throws {
        let currentVersion = try schemaVersion()
        guard currentVersion < SchemaVersion.current else { return }

        try inTransaction {
            if currentVersion < 1 {
                try migrateToV1()
                try setSchemaVersion(1)
            }

            if currentVersion < 2 {
                try migrateToV2()
                try setSchemaVersion(2)
            }

            if currentVersion < 3 {
                try migrateToV3()
                try setSchemaVersion(3)
            }

            if currentVersion < 4 {
                try migrateToV4()
                try setSchemaVersion(4)
            }

            if currentVersion < 5 {
                try migrateToV5()
                try setSchemaVersion(5)
            }

            if currentVersion < 6 {
                try migrateToV6()
                try setSchemaVersion(6)
            }

            if currentVersion < 7 {
                try migrateToV7()
                try setSchemaVersion(7)
            }

            if currentVersion < 8 {
                try migrateToV8()
                try setSchemaVersion(8)
            }

            if currentVersion < 9 {
                try migrateToV9()
                try setSchemaVersion(9)
            }

            if currentVersion < 10 {
                try migrateToV10()
                try setSchemaVersion(10)
            }

            if currentVersion < 11 {
                try migrateToV11()
                try setSchemaVersion(11)
            }

            if currentVersion < 12 {
                try migrateToV12()
                try setSchemaVersion(12)
            }

            if currentVersion < 13 {
                try migrateToV13()
                try setSchemaVersion(13)
            }

            if currentVersion < 14 {
                try migrateToV14()
                try setSchemaVersion(14)
            }
        }
    }

    private func migrateToV1() throws {
        try execute(
            """
            CREATE TABLE IF NOT EXISTS transactions (
                id TEXT PRIMARY KEY,
                type TEXT NOT NULL,
                amount TEXT NOT NULL,
                category_id TEXT NOT NULL,
                category_name TEXT NOT NULL,
                category_icon TEXT NOT NULL,
                category_color_hex TEXT NOT NULL DEFAULT '#2A9D8F',
                note TEXT NOT NULL,
                created_at REAL NOT NULL,
                client_idempotency_key TEXT NOT NULL DEFAULT ''
            );
            """
        )

        try execute(
            """
            CREATE TABLE IF NOT EXISTS streak_state (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                current_count INTEGER NOT NULL,
                last_activity_date REAL,
                picture_level INTEGER NOT NULL DEFAULT 0,
                picture_active_day_keys TEXT NOT NULL DEFAULT ''
            );
            """
        )

        try execute(
            """
            CREATE TABLE IF NOT EXISTS app_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            """
        )

        try execute(
            """
            CREATE TABLE IF NOT EXISTS user_profile (
                id TEXT PRIMARY KEY,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL,
                language TEXT NOT NULL,
                timezone_identifier TEXT NOT NULL,
                base_currency TEXT NOT NULL,
                onboarding_completed INTEGER NOT NULL,
                reminders_enabled INTEGER NOT NULL
            );
            """
        )
    }

    private func migrateToV2() throws {
        try execute(
            """
            CREATE TABLE IF NOT EXISTS categories (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                icon TEXT NOT NULL
            );
            """
        )
    }

    private func migrateToV3() throws {
        try addColumnIfNeeded(table: "categories", column: "color_hex", definition: "TEXT NOT NULL DEFAULT '#2A9D8F'")
        try addColumnIfNeeded(table: "transactions", column: "category_color_hex", definition: "TEXT NOT NULL DEFAULT '#2A9D8F'")
    }

    private func migrateToV4() throws {
        try execute(
            """
            CREATE TABLE IF NOT EXISTS category_aliases (
                id TEXT PRIMARY KEY,
                phrase TEXT NOT NULL,
                normalized_phrase TEXT NOT NULL UNIQUE,
                category_id TEXT NOT NULL
            );
            """
        )
    }

    private func migrateToV5() throws {
        try addColumnIfNeeded(table: "transactions", column: "currency_code", definition: "TEXT NOT NULL DEFAULT 'USD'")
    }

    private func migrateToV6() throws {
        try addColumnIfNeeded(table: "streak_state", column: "picture_level", definition: "INTEGER NOT NULL DEFAULT 0")
    }

    private func migrateToV7() throws {
        try addColumnIfNeeded(table: "streak_state", column: "picture_active_day_keys", definition: "TEXT NOT NULL DEFAULT ''")
    }

    private func migrateToV8() throws {
        try addColumnIfNeeded(table: "transactions", column: "client_idempotency_key", definition: "TEXT NOT NULL DEFAULT ''")
        try addColumnIfNeeded(table: "transactions", column: "sync_status", definition: "TEXT NOT NULL DEFAULT 'pending'")
        try addColumnIfNeeded(table: "transactions", column: "retry_count", definition: "INTEGER NOT NULL DEFAULT 0")
        try addColumnIfNeeded(table: "transactions", column: "next_retry_at", definition: "REAL")
        try execute(
            """
            UPDATE transactions
            SET client_idempotency_key = id
            WHERE client_idempotency_key = '';
            """
        )
    }

    private func migrateToV9() throws {
        try execute(
            """
            CREATE UNIQUE INDEX IF NOT EXISTS transactions_client_idempotency_key_unique
            ON transactions(client_idempotency_key);
            """
        )
    }

    private func migrateToV10() throws {
        try addColumnIfNeeded(table: "transactions", column: "deleted_at", definition: "REAL")
    }

    private func migrateToV11() throws {
        try execute(
            """
            CREATE INDEX IF NOT EXISTS idx_transactions_occurred_at
            ON transactions(created_at DESC);
            """
        )

        try execute(
            """
            CREATE INDEX IF NOT EXISTS idx_transactions_deleted_at
            ON transactions(deleted_at);
            """
        )
    }

    private func migrateToV12() throws {
        try execute(
            """
            CREATE TABLE IF NOT EXISTS accounts (
                id TEXT PRIMARY KEY,
                code TEXT NOT NULL UNIQUE,
                name TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                is_system INTEGER NOT NULL DEFAULT 1,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL,
                deleted_at INTEGER NULL
            );
            """
        )

        let now = Int(Date().timeIntervalSince1970)
        try seedSystemAccount(id: Account.mainID, code: "main", name: "Основной", sortOrder: 0, timestamp: now)
        try seedSystemAccount(id: Account.extraID, code: "extra", name: "Дополнительный", sortOrder: 1, timestamp: now)
        try seedSystemAccount(id: Account.reserveID, code: "reserve", name: "Запасной", sortOrder: 2, timestamp: now)

        try addColumnIfNeeded(table: "transactions", column: "account_id", definition: "TEXT NOT NULL DEFAULT 'main'")
        try execute(
            """
            UPDATE transactions
            SET account_id = 'main'
            WHERE account_id IS NULL OR TRIM(account_id) = '';
            """
        )

        try execute(
            """
            CREATE INDEX IF NOT EXISTS idx_transactions_account_id
            ON transactions(account_id);
            """
        )
    }

    private func seedSystemAccount(
        id: String,
        code: String,
        name: String,
        sortOrder: Int,
        timestamp: Int
    ) throws {
        try withStatement(
            """
            INSERT INTO accounts (
                id, code, name, sort_order, is_system, is_active, created_at, updated_at, deleted_at
            ) VALUES (?, ?, ?, ?, 1, 0, ?, ?, NULL)
            ON CONFLICT(id) DO UPDATE SET
                code = excluded.code,
                sort_order = excluded.sort_order,
                is_system = 1,
                updated_at = accounts.updated_at;
            """
        ) { statement in
            try bind(text: id, at: 1, in: statement)
            try bind(text: code, at: 2, in: statement)
            try bind(text: name, at: 3, in: statement)
            try bind(int: Int32(sortOrder), at: 4, in: statement)
            try bind(int: Int32(timestamp), at: 5, in: statement)
            try bind(int: Int32(timestamp), at: 6, in: statement)
            try stepDone(statement, message: "Failed to seed system account")
        }
    }

    private func migrateToV13() throws {
        try execute(
            """
            UPDATE accounts
            SET is_active = 0
            WHERE code IN ('main', 'extra', 'reserve');
            """
        )
    }

    private func migrateToV14() throws {
        try addColumnIfNeeded(table: "transactions", column: "user_id", definition: "TEXT")

        try execute(
            """
            CREATE INDEX IF NOT EXISTS idx_transactions_user_id
            ON transactions(user_id);
            """
        )
    }

    private func schemaVersion() throws -> Int {
        try withStatement("PRAGMA user_version;") { statement in
            guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
            return Int(sqlite3_column_int(statement, 0))
        }
    }

    private func setSchemaVersion(_ version: Int) throws {
        try execute("PRAGMA user_version = \(version);")
    }

    private func addColumnIfNeeded(table: String, column: String, definition: String) throws {
        let existingColumns = try tableColumns(for: table)
        guard existingColumns.contains(column) == false else { return }
        try execute("ALTER TABLE \(table) ADD COLUMN \(column) \(definition);")
    }

    private func tableColumns(for table: String) throws -> [String] {
        try withStatement("PRAGMA table_info(\(table));") { statement in
            var columns: [String] = []

            while sqlite3_step(statement) == SQLITE_ROW {
                guard let rawValue = sqlite3_column_text(statement, 1) else { continue }
                columns.append(String(cString: rawValue))
            }

            return columns
        }
    }

    private func lastErrorMessage() -> String {
        guard let handle, let message = sqlite3_errmsg(handle) else {
            return "Unknown SQLite error"
        }
        return String(cString: message)
    }

    private func withLockedAccess<T>(_ body: () throws -> T) throws -> T {
        if DispatchQueue.getSpecific(key: queueKey) == queueContext {
            return try body()
        }

        return try accessQueue.sync {
            try body()
        }
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
