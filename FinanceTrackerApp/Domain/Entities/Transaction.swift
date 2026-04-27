import Foundation

enum TransactionType: String, CaseIterable, Codable, Hashable, Identifiable {
    case income
    case expense

    var id: String { rawValue }
}

struct Transaction: Identifiable, Equatable, Hashable {
    let id: UUID
    let type: TransactionType
    let amount: Decimal
    let currencyCode: String
    let category: Category
    let note: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        type: TransactionType,
        amount: Decimal,
        currencyCode: String = "USD",
        category: Category,
        note: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.currencyCode = currencyCode
        self.category = category
        self.note = note
        self.createdAt = createdAt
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

    var occurredAt: Date {
        createdAt
    }

    var deletedAt: Date? {
        nil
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
