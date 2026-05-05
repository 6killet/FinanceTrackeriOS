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

    @discardableResult
    func add(_ transaction: Transaction) -> Transaction {
        let transactionToSave: Transaction
        if transactions.contains(where: { $0.id == transaction.id }) {
            transactionToSave = Transaction(
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                category: transaction.category,
                note: transaction.note,
                createdAt: transaction.createdAt
            )
        } else {
            transactionToSave = transaction
        }

        transactions.append(transactionToSave)
        return transactionToSave
    }

    func update(_ transaction: Transaction) {
        guard let index = transactions.firstIndex(where: { $0.id == transaction.id }) else {
            add(transaction)
            return
        }

        transactions[index] = transaction
    }

    func delete(id: UUID) {
        transactions.removeAll { $0.id == id }
    }

    func getLatest(limit: Int) -> [Transaction] {
        Array(getAll().prefix(limit))
    }

    func getTodayTransactions() -> [Transaction] {
        getAll().filter { calendar.isDateInToday($0.createdAt) }
    }

    func replaceAll(with transactions: [Transaction]) {
        self.transactions = transactions
    }
}
