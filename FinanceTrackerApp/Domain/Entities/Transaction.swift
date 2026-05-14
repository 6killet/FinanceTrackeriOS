import Foundation

enum TransactionType: String, CaseIterable, Codable, Hashable, Identifiable {
    case income
    case expense

    var id: String { rawValue }
}

enum TransactionSyncStatus: String, Codable, Hashable {
    case pending
    case synced
    case failed
}

struct Transaction: Identifiable, Equatable, Hashable {
    static let maxNoteLength = 200
    static let maxRawInputLength = 300
    static let maxAmount = Decimal(999_999_999)
    static let maxAddsPerMinute = 5
    static let maxAddsPerHour = 20
    static let maxAddsPerDay = 50

    let id: UUID
    let userId: UUID?
    let type: TransactionType
    let amount: Decimal
    let currencyCode: String
    let accountID: String
    let category: Category
    let note: String
    let createdAt: Date
    let clientIdempotencyKey: String
    let syncStatus: TransactionSyncStatus
    let retryCount: Int
    let nextRetryAt: Date?
    let deletedAt: Date?

    init(
        id: UUID = UUID(),
        userId: UUID? = nil,
        type: TransactionType,
        amount: Decimal,
        currencyCode: String = "USD",
        accountID: String = Account.mainID,
        category: Category,
        note: String,
        createdAt: Date = Date(),
        clientIdempotencyKey: String = UUID().uuidString,
        syncStatus: TransactionSyncStatus = .pending,
        retryCount: Int = 0,
        nextRetryAt: Date? = nil,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.userId = userId
        self.type = type
        self.amount = Self.normalizedAmount(amount)
        self.currencyCode = currencyCode
        self.accountID = Self.normalizedAccountID(accountID)
        self.category = category
        self.note = note.limited(to: Self.maxNoteLength)
        self.createdAt = createdAt
        self.clientIdempotencyKey = Self.normalizedClientIdempotencyKey(clientIdempotencyKey, fallbackID: id)
        self.syncStatus = syncStatus
        self.retryCount = max(retryCount, 0)
        self.nextRetryAt = nextRetryAt
        self.deletedAt = deletedAt
    }

    private static func normalizedClientIdempotencyKey(_ value: String, fallbackID: UUID) -> String {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard UUID(uuidString: trimmedValue) != nil else { return fallbackID.uuidString }
        return trimmedValue
    }

    private static func normalizedAccountID(_ value: String) -> String {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedValue.isEmpty == false else { return Account.mainID }
        return trimmedValue
    }

    private static func normalizedAmount(_ amount: Decimal) -> Decimal {
        min(max(amount, 0), maxAmount)
    }

    var amountMinorUnits: Int {
        let minorUnits = (amount * Decimal(100)).rounded(scale: 0)
        return NSDecimalNumber(decimal: minorUnits).intValue
    }

    var currency: String {
        currencyCode
    }

    var categoryID: UUID {
        category.id
    }

    var rawInput: String {
        note
    }

    // created_at currently used as occurred_at for MVP simplicity.
    var occurredAt: Date {
        createdAt
    }

}

private extension String {
    func limited(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        return String(prefix(maxLength))
    }
}

private extension Decimal {
    func rounded(scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }
}
