import Foundation

final class InMemoryTransactionRepository: TransactionRepository {
    private var transactions: [Transaction]
    private let calendar: Calendar

    init(
        transactions: [Transaction] = [],
        calendar: Calendar = .current
    ) {
        self.transactions = transactions
        self.calendar = calendar
    }

    func getAll() -> [Transaction] {
        transactions.sorted { $0.createdAt > $1.createdAt }
    }

    func add(_ transaction: Transaction) {
        if let index = transactions.firstIndex(where: { $0.id == transaction.id || $0.clientIdempotencyKey == transaction.clientIdempotencyKey }) {
            transactions[index] = transaction
            return
        }

        transactions.append(transaction)
    }

    func update(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else {
            add(transaction)
            return
        }

        transactions[index] = transaction
    }

    func delete(id: UUID) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let transaction = transactions[index]
        transactions[index] = Transaction(
            id: transaction.id,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            category: transaction.category,
            note: transaction.note,
            createdAt: transaction.createdAt,
            clientIdempotencyKey: transaction.clientIdempotencyKey,
            syncStatus: .pending,
            retryCount: transaction.retryCount,
            nextRetryAt: transaction.nextRetryAt,
            deletedAt: transaction.deletedAt ?? Date()
        )
    }

    func getLatest(limit: Int) -> [Transaction] {
        Array(getAll().filter { $0.deletedAt == nil }.prefix(limit))
    }

    func getTodayTransactions() -> [Transaction] {
        getAll().filter { $0.deletedAt == nil && calendar.isDateInToday($0.createdAt) }
    }

    func replaceAll(with transactions: [Transaction]) {
        self.transactions = transactions
    }
}
