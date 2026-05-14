import Foundation

protocol TransactionRepository: AnyObject {
    func getAll() -> [Transaction]
    @discardableResult
    func add(_ transaction: Transaction) -> Transaction
    func update(_ transaction: Transaction)
    func delete(id: UUID)
    func getLatest(limit: Int) -> [Transaction]
    func getTodayTransactions() -> [Transaction]
    func getRecentActiveHistoryTransactions(dayLimit: Int) -> [Transaction]
    func getActiveHistoryTransactions(monthContaining date: Date) -> [Transaction]
    func getActiveHistoryMonths() -> [Date]
    func replaceAll(with transactions: [Transaction])
    func getTransactionsNeedingSync() -> [Transaction]
    func syncStatusCount(_ status: TransactionSyncStatus) -> Int
    func assignGuestTransactions(to userId: UUID)
    func markSynced(id: UUID)
    func markFailed(id: UUID, nextRetryAt: Date?)
}
