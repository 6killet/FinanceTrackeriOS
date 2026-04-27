import Combine
import Foundation

final class TransactionStore: ObservableObject {
    @Published private(set) var transactions: [Transaction] = []
    @Published private(set) var categories: [Category] = []
    @Published private(set) var isMockDataEnabled: Bool

    private let repository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let streakRepository: StreakRepository
    private let analyticsStore: LocalAnalyticsStore
    private let summaryBuilder: DailySummaryBuilder
    private let streakCalculator: StreakCalculator
    private let mockTransactions: [Transaction]

    init(
        repository: TransactionRepository,
        categoryRepository: CategoryRepository,
        streakRepository: StreakRepository,
        mockTransactions: [Transaction],
        analyticsStore: LocalAnalyticsStore,
        isMockDataEnabled: Bool = false,
        summaryBuilder: DailySummaryBuilder = DailySummaryBuilder(),
        streakCalculator: StreakCalculator = StreakCalculator()
    ) {
        self.repository = repository
        self.categoryRepository = categoryRepository
        self.streakRepository = streakRepository
        self.mockTransactions = mockTransactions.sorted { $0.createdAt > $1.createdAt }
        self.analyticsStore = analyticsStore
        self.isMockDataEnabled = isMockDataEnabled
        self.summaryBuilder = summaryBuilder
        self.streakCalculator = streakCalculator

        if repository.getAll().isEmpty, isMockDataEnabled {
            repository.replaceAll(with: self.mockTransactions)
        }

        load()
    }

    func load() {
        categories = categoryRepository.getAll()
        transactions = repository.getAll()
        streakRepository.save(makeStreak(from: transactions))
    }

    func add(_ transaction: Transaction) {
        repository.add(transaction)
        analyticsStore.track(
            "transaction_created",
            metadata: [
                "transaction_id": transaction.id.uuidString,
                "type": transaction.type.rawValue,
                "category": transaction.category.name
            ]
        )
        load()
    }

    func delete(id: UUID) {
        repository.delete(id: id)
        analyticsStore.track(
            "transaction_deleted",
            metadata: ["transaction_id": id.uuidString]
        )
        load()
    }

    func update(_ transaction: Transaction) {
        repository.update(transaction)
        analyticsStore.track(
            "transaction_updated",
            metadata: [
                "transaction_id": transaction.id.uuidString,
                "type": transaction.type.rawValue,
                "category": transaction.category.name
            ]
        )
        load()
    }

    func todayTransactions() -> [Transaction] {
        repository.getTodayTransactions()
    }

    func todaySummary() -> DailySummary {
        summaryBuilder.makeSummary(from: todayTransactions())
    }

    func streak() -> Streak {
        streakRepository.get()
    }

    func addCategory(_ category: Category) {
        categoryRepository.add(category)
        load()
    }

    func updateCategory(_ category: Category) {
        categoryRepository.update(category)
        let updatedTransactions = repository.getAll().map { transaction in
            guard transaction.category.id == category.id else { return transaction }

            return Transaction(
                id: transaction.id,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                category: category,
                note: transaction.note,
                createdAt: transaction.createdAt
            )
        }
        repository.replaceAll(with: updatedTransactions)
        load()
    }

    func deleteCategory(id: UUID) {
        categoryRepository.delete(id: id)
        load()
    }

    func setMockDataEnabled(_ isEnabled: Bool) {
        guard isMockDataEnabled != isEnabled else { return }
        isMockDataEnabled = isEnabled
        repository.replaceAll(with: isEnabled ? mockTransactions : [])
        load()
    }

    private func makeStreak(from transactions: [Transaction]) -> Streak {
        let uniqueDays = Set(transactions.map { Calendar.current.startOfDay(for: $0.createdAt) }).sorted()

        return uniqueDays.reduce(Streak()) { current, day in
            streakCalculator.updateStreak(current: current, newTransactionDate: day)
        }
    }
}
