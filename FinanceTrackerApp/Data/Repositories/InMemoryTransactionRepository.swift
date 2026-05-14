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
        if transactions.contains(where: { $0.id == transaction.id || $0.clientIdempotencyKey == transaction.clientIdempotencyKey }) {
            transactionToSave = Transaction(
                userId: transaction.userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: transaction.accountID,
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
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let transaction = transactions[index]
        transactions[index] = Transaction(
            id: transaction.id,
            userId: transaction.userId,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: transaction.accountID,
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

    func getRecentActiveHistoryTransactions(dayLimit: Int) -> [Transaction] {
        let cappedDayLimit = min(dayLimit, 50)
        guard cappedDayLimit > 0 else { return [] }

        let activeTransactions = transactions
            .filter { $0.deletedAt == nil }
            .sorted { $0.occurredAt > $1.occurredAt }
        let recentDays = Array(
            Set(activeTransactions.map { calendar.startOfDay(for: $0.occurredAt) })
                .sorted(by: >)
                .prefix(cappedDayLimit)
        )
        let recentDaySet = Set(recentDays)

        return activeTransactions
            .filter { recentDaySet.contains(calendar.startOfDay(for: $0.occurredAt)) }
            .sorted { $0.occurredAt > $1.occurredAt }
    }

    func getActiveHistoryTransactions(monthContaining date: Date) -> [Transaction] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: date)
        else {
            return []
        }

        return transactions
            .filter {
                $0.deletedAt == nil
                    && $0.occurredAt >= monthInterval.start
                    && $0.occurredAt < monthInterval.end
            }
            .sorted { $0.occurredAt > $1.occurredAt }
    }

    func getActiveHistoryMonths() -> [Date] {
        let monthStarts = transactions
            .filter { $0.deletedAt == nil }
            .compactMap { calendar.dateInterval(of: .month, for: $0.occurredAt)?.start }

        return Set(monthStarts).sorted(by: >)
    }

    func replaceAll(with transactions: [Transaction]) {
        self.transactions = transactions
    }

    func getTransactionsNeedingSync() -> [Transaction] {
        transactions
            .filter { $0.syncStatus != .synced }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func syncStatusCount(_ status: TransactionSyncStatus) -> Int {
        transactions.filter { $0.syncStatus == status }.count
    }

    func assignGuestTransactions(to userId: UUID) {
        transactions = transactions.map { transaction in
            guard transaction.userId == nil else { return transaction }

            return Transaction(
                id: transaction.id,
                userId: userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: transaction.accountID,
                category: transaction.category,
                note: transaction.note,
                createdAt: transaction.createdAt,
                clientIdempotencyKey: transaction.clientIdempotencyKey,
                syncStatus: transaction.syncStatus,
                retryCount: transaction.retryCount,
                nextRetryAt: transaction.nextRetryAt,
                deletedAt: transaction.deletedAt
            )
        }
    }

    func markSynced(id: UUID) {
        updateSyncFields(id: id, syncStatus: .synced, retryCountDelta: -Int.max, nextRetryAt: nil)
    }

    func markFailed(id: UUID, nextRetryAt: Date?) {
        updateSyncFields(id: id, syncStatus: .failed, retryCountDelta: 1, nextRetryAt: nextRetryAt)
    }

    private func updateSyncFields(
        id: UUID,
        syncStatus: TransactionSyncStatus,
        retryCountDelta: Int,
        nextRetryAt: Date?
    ) {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        let transaction = transactions[index]
        transactions[index] = Transaction(
            id: transaction.id,
            userId: transaction.userId,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: transaction.accountID,
            category: transaction.category,
            note: transaction.note,
            createdAt: transaction.createdAt,
            clientIdempotencyKey: transaction.clientIdempotencyKey,
            syncStatus: syncStatus,
            retryCount: syncStatus == .synced ? 0 : max(transaction.retryCount + retryCountDelta, 0),
            nextRetryAt: nextRetryAt,
            deletedAt: transaction.deletedAt
        )
    }
}
