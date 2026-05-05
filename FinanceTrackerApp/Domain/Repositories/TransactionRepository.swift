import Foundation

protocol TransactionRepository: AnyObject {
    func getAll() -> [Transaction]
    @discardableResult
    func add(_ transaction: Transaction) -> Transaction
    func update(_ transaction: Transaction)
    func delete(id: UUID)
    func getLatest(limit: Int) -> [Transaction]
    func getTodayTransactions() -> [Transaction]
    func replaceAll(with transactions: [Transaction])
}
