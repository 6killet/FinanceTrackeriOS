import Combine
import Foundation

final class TransactionStore: ObservableObject {
    @Published private(set) var transactions: [Transaction] = []
    @Published private(set) var categories: [Category] = []
    @Published private(set) var isMockDataEnabled: Bool

    private let repository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let streakRepository: StreakRepository
    private let appSettingsRepository: AppSettingsRepository?
    private let analyticsStore: LocalAnalyticsStore
    private let summaryBuilder: DailySummaryBuilder
    private let streakCalculator: StreakCalculator
    private let mockTransactions: [Transaction]
    private var transactionAddDates: [Date] = []
    private var previousStreakCount: Int = 0

    init(
        repository: TransactionRepository,
        categoryRepository: CategoryRepository,
        streakRepository: StreakRepository,
        mockTransactions: [Transaction],
        analyticsStore: LocalAnalyticsStore,
        appSettingsRepository: AppSettingsRepository? = nil,
        isMockDataEnabled: Bool = false,
        summaryBuilder: DailySummaryBuilder = DailySummaryBuilder(),
        streakCalculator: StreakCalculator = StreakCalculator()
    ) {
        self.repository = repository
        self.categoryRepository = categoryRepository
        self.streakRepository = streakRepository
        self.appSettingsRepository = appSettingsRepository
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
        let existingStreak = streakRepository.get()
        let updatedStreak = makeStreak(from: activeTransactions, previousStreak: existingStreak)
        previousStreakCount = existingStreak.currentCount
        streakRepository.save(updatedStreak)

        if existingStreak.currentCount > 0, updatedStreak.currentCount == 0 {
            analyticsStore.track("streak_lost")
        }
    }

    @discardableResult
    func add(_ transaction: Transaction) -> Transaction? {
        let now = Date()
        guard canAddTransaction(now: now) else { return nil }

        let transactionToSave: Transaction
        if transactions.contains(where: { $0.id == transaction.id }) {
            transactionToSave = Transaction(
                userId: transaction.userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: accountIDForNewTransaction(transaction.accountID),
                category: transaction.category,
                note: transaction.note,
                createdAt: transaction.createdAt
            )
        } else {
            transactionToSave = normalizedTransactionForAdd(transaction)
        }

        let persistedTransaction = repository.add(transactionToSave)
        recordTransactionAdd(now: now)
        analyticsStore.track(
            "transaction_added",
            metadata: [
                "transaction_id": persistedTransaction.id.uuidString,
                "type": persistedTransaction.type.rawValue,
                "category": persistedTransaction.category.name
            ]
        )
        analyticsStore.trackOnce("first_transaction")
        load()
        trackStreakEventsIfNeeded()
        return persistedTransaction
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
        let updatedTransaction = normalizedTransactionForUpdate(
            transactionPreservingExistingClientKey(transaction)
        )
        repository.update(updatedTransaction)
        analyticsStore.track(
            "transaction_updated",
            metadata: [
                "transaction_id": updatedTransaction.id.uuidString,
                "type": updatedTransaction.type.rawValue,
                "category": updatedTransaction.category.name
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

    func recentHistoryTransactions(dayLimit: Int = 30) -> [Transaction] {
        repository.getRecentActiveHistoryTransactions(dayLimit: dayLimit)
    }

    func historyTransactions(monthContaining date: Date) -> [Transaction] {
        repository.getActiveHistoryTransactions(monthContaining: date)
    }

    func historyMonths() -> [Date] {
        repository.getActiveHistoryMonths()
    }

    func streak() -> Streak {
        streakRepository.get()
    }

    func addCategory(_ category: Category) {
        guard categories.count < Category.maxCategories else { return }
        categoryRepository.add(category)
        load()
    }

    func updateCategory(_ category: Category) {
        categoryRepository.update(category)
        let updatedTransactions = repository.getAll().map { transaction in
            guard transaction.category.id == category.id else { return transaction }

            return Transaction(
                id: transaction.id,
                userId: transaction.userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: transaction.accountID,
                category: category,
                note: transaction.note,
                createdAt: transaction.createdAt,
                clientIdempotencyKey: transaction.clientIdempotencyKey,
                syncStatus: transaction.syncStatus,
                retryCount: transaction.retryCount,
                nextRetryAt: transaction.nextRetryAt,
                deletedAt: transaction.deletedAt
            )
        }
        repository.replaceAll(with: updatedTransactions)
        load()
    }

    func deleteCategory(id: UUID) {
        categoryRepository.delete(id: id)
        load()
    }

    func moveTransactions(fromAccountID accountID: String, toAccountID destinationAccountID: String) {
        let updatedTransactions = repository.getAll().map { transaction in
            guard transaction.accountID == accountID else { return transaction }

            return Transaction(
                id: transaction.id,
                userId: transaction.userId,
                type: transaction.type,
                amount: transaction.amount,
                currencyCode: transaction.currencyCode,
                accountID: destinationAccountID,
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

        repository.replaceAll(with: updatedTransactions)
        load()
    }

    func setMockDataEnabled(_ isEnabled: Bool) {
        guard isMockDataEnabled != isEnabled else { return }
        isMockDataEnabled = isEnabled
        repository.replaceAll(with: isEnabled ? mockTransactions : [])
        load()
    }

    private var activeTransactions: [Transaction] {
        transactions.filter { $0.deletedAt == nil }
    }

    private func canAddTransaction(now: Date) -> Bool {
        let activeCreatedDates = activeTransactions.map(\.createdAt)

        return transactionCount(
            savedDates: activeCreatedDates,
            recentAddDates: transactionAddDates,
            since: now.addingTimeInterval(-60)
        ) < Transaction.maxAddsPerMinute
            && transactionCount(
                savedDates: activeCreatedDates,
                recentAddDates: transactionAddDates,
                since: now.addingTimeInterval(-3_600)
            ) < Transaction.maxAddsPerHour
            && transactionCount(
                savedDates: activeCreatedDates,
                recentAddDates: transactionAddDates,
                since: now.addingTimeInterval(-86_400)
            ) < Transaction.maxAddsPerDay
    }

    private func transactionCount(savedDates: [Date], recentAddDates: [Date], since startDate: Date) -> Int {
        max(
            savedDates.filter { $0 >= startDate }.count,
            recentAddDates.filter { $0 >= startDate }.count
        )
    }

    private func recordTransactionAdd(now: Date) {
        transactionAddDates.append(now)
        transactionAddDates = transactionAddDates.filter { $0 >= now.addingTimeInterval(-86_400) }
    }

    private func trackStreakEventsIfNeeded() {
        let currentStreak = streakRepository.get().currentCount
        if previousStreakCount == 0, currentStreak > 0 {
            analyticsStore.track("streak_started")
        } else if previousStreakCount > 0, currentStreak == 0 {
            analyticsStore.track("streak_lost")
        }

        previousStreakCount = currentStreak
    }

    private func transactionPreservingExistingClientKey(_ transaction: Transaction) -> Transaction {
        guard
            let existingTransaction = transactions.first(where: { $0.id == transaction.id }),
            existingTransaction.clientIdempotencyKey != transaction.clientIdempotencyKey
        else {
            return transaction
        }

        return Transaction(
            id: transaction.id,
            userId: transaction.userId ?? existingTransaction.userId,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: accountIDForUpdatedTransaction(transaction.accountID, existingTransaction: existingTransaction),
            category: transaction.category,
            note: transaction.note,
            createdAt: transaction.createdAt,
            clientIdempotencyKey: existingTransaction.clientIdempotencyKey,
            syncStatus: transaction.syncStatus,
            retryCount: transaction.retryCount,
            nextRetryAt: transaction.nextRetryAt,
            deletedAt: transaction.deletedAt
        )
    }

    private var accountsEnabled: Bool {
        appSettingsRepository?.get().accountsEnabled ?? false
    }

    private func accountIDForNewTransaction(_ requestedAccountID: String) -> String {
        accountsEnabled ? normalizedAccountID(requestedAccountID) : Account.mainID
    }

    private func accountIDForUpdatedTransaction(
        _ requestedAccountID: String,
        existingTransaction: Transaction?
    ) -> String {
        guard accountsEnabled else {
            return existingTransaction?.accountID ?? Account.mainID
        }

        return normalizedAccountID(requestedAccountID)
    }

    private func normalizedTransactionForAdd(_ transaction: Transaction) -> Transaction {
        Transaction(
            id: transaction.id,
            userId: transaction.userId,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: accountIDForNewTransaction(transaction.accountID),
            category: transaction.category,
            note: transaction.note,
            createdAt: transaction.createdAt,
            clientIdempotencyKey: transaction.clientIdempotencyKey,
            syncStatus: .pending,
            retryCount: transaction.retryCount,
            nextRetryAt: transaction.nextRetryAt,
            deletedAt: transaction.deletedAt
        )
    }

    private func normalizedTransactionForUpdate(_ transaction: Transaction) -> Transaction {
        let existingTransaction = transactions.first { $0.id == transaction.id }

        return Transaction(
            id: transaction.id,
            userId: transaction.userId ?? existingTransaction?.userId,
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: accountIDForUpdatedTransaction(transaction.accountID, existingTransaction: existingTransaction),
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

    private func normalizedAccountID(_ accountID: String) -> String {
        let trimmedAccountID = accountID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedAccountID.isEmpty == false else { return Account.mainID }
        return trimmedAccountID
    }

    private func makeStreak(from transactions: [Transaction], previousStreak: Streak = Streak()) -> Streak {
        let calendar = Calendar.current
        let uniqueDays = Set(transactions.map { calendar.startOfDay(for: $0.createdAt) }).sorted()
        let transactionDayKeys = Set(uniqueDays.map { Streak.pictureDayKey(for: $0, calendar: calendar) })
        let pictureActiveDayKeys = previousStreak.pictureActiveDayKeys.union(transactionDayKeys)
        let historicalStreak = uniqueDays.reduce(
            Streak(
                pictureLevel: previousStreak.pictureLevel,
                pictureActiveDayKeys: pictureActiveDayKeys
            )
        ) { current, day in
            streakCalculator.updateStreak(current: current, newTransactionDate: day)
        }
        let pictureLevel = max(previousStreak.pictureLevel, pictureActiveDayKeys.count)

        guard let lastActivityDate = historicalStreak.lastActivityDate else {
            return Streak(
                pictureLevel: pictureLevel,
                pictureActiveDayKeys: pictureActiveDayKeys
            )
        }

        let today = calendar.startOfDay(for: Date())
        let lastDay = calendar.startOfDay(for: lastActivityDate)
        let daysSinceLastActivity = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
        let currentCount = daysSinceLastActivity <= 1 ? historicalStreak.currentCount : 0

        return Streak(
            currentCount: currentCount,
            lastActivityDate: lastActivityDate,
            pictureLevel: pictureLevel,
            pictureActiveDayKeys: pictureActiveDayKeys
        )
    }
}
