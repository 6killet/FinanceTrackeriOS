import Combine
import Foundation

struct HistoryDaySection: Identifiable, Equatable {
    let id: Date
    let date: Date
    let transactions: [Transaction]

    var dayExpenseTotalMinorUnits: Int {
        transactions
            .filter { $0.type == .expense }
            .reduce(0) { $0 + $1.amountMinorUnits }
    }

    var dayIncomeTotalMinorUnits: Int {
        transactions
            .filter { $0.type == .income }
            .reduce(0) { $0 + $1.amountMinorUnits }
    }
}

struct HistoryMonthOption: Identifiable, Equatable {
    let startDate: Date

    var id: Date {
        startDate
    }
}

final class HistoryViewModel: ObservableObject {
    @Published private(set) var sections: [HistoryDaySection]
    @Published private(set) var isLoading = false
    @Published private(set) var pendingUndoTransaction: Transaction?
    @Published private(set) var monthOptions: [HistoryMonthOption] = []
    @Published private(set) var selectedMonthStart: Date?
    @Published private(set) var selectedAccountID: String?
    private var transactions: [Transaction]
    private let store: TransactionStore
    private let calendar: Calendar
    private var cancellables: Set<AnyCancellable> = []
    private var undoResetWorkItem: DispatchWorkItem?
    private var sectionBuildTask: Task<Void, Never>?
    private let recentDayLimit = 30

    init(container: DependencyContainer, calendar: Calendar = .current) {
        self.store = container.transactionStore
        self.calendar = calendar
        self.transactions = []
        self.sections = []
        refreshHistory()

        store.$transactions
            .dropFirst()
            .removeDuplicates { previous, current in
                previous == current
            }
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                // Future improvement: debounce rapid consecutive writes if history data grows large.
                self.refreshHistory()
            }
            .store(in: &cancellables)
    }

    deinit {
        sectionBuildTask?.cancel()
    }

    func deleteTransaction(id: UUID) {
        guard let transaction = transactions.first(where: { $0.id == id }) else { return }
        pendingUndoTransaction = transaction
        scheduleUndoReset()
        store.delete(id: id)
    }

    func updateTransaction(_ updatedTransaction: Transaction) {
        clearPendingUndo()
        store.update(updatedTransaction)
    }

    func undoLastDeletion() {
        guard let pendingUndoTransaction else { return }
        clearPendingUndo()
        store.add(pendingUndoTransaction)
    }

    func clearPendingUndo() {
        undoResetWorkItem?.cancel()
        undoResetWorkItem = nil
        pendingUndoTransaction = nil
    }

    func showRecentDays() {
        selectedMonthStart = nil
        refreshHistory()
    }

    func showMonth(startDate: Date) {
        selectedMonthStart = calendar.dateInterval(of: .month, for: startDate)?.start ?? startDate
        refreshHistory()
    }

    func selectAccount(id: String?) {
        selectedAccountID = id
        refreshHistory()
    }

    private static func makeSections(from transactions: [Transaction]) -> [HistoryDaySection] {
        let grouped = Dictionary(grouping: transactions) {
            Calendar.current.startOfDay(for: $0.occurredAt)
        }

        return grouped
            .map { date, transactions in
                HistoryDaySection(
                    id: date,
                    date: date,
                    transactions: transactions.sorted { $0.occurredAt > $1.occurredAt }
                )
            }
            .sorted { $0.date > $1.date }
    }

    private func refreshHistory() {
        monthOptions = store.historyMonths().map(HistoryMonthOption.init(startDate:))

        if let selectedMonthStart {
            let monthStillExists = monthOptions.contains { calendar.isDate($0.startDate, equalTo: selectedMonthStart, toGranularity: .month) }
            if monthStillExists {
                transactions = filteredBySelectedAccount(store.historyTransactions(monthContaining: selectedMonthStart))
                rebuildSections(using: transactions)
                return
            }

            self.selectedMonthStart = nil
        }

        transactions = filteredBySelectedAccount(store.recentHistoryTransactions(dayLimit: recentDayLimit))
        rebuildSections(using: transactions)
    }

    private func filteredBySelectedAccount(_ transactions: [Transaction]) -> [Transaction] {
        guard let selectedAccountID else { return transactions }
        return transactions.filter { $0.accountID == selectedAccountID }
    }

    private func rebuildSections(using transactions: [Transaction]) {
        sectionBuildTask?.cancel()
        isLoading = true

        sectionBuildTask = Task.detached(priority: .userInitiated) { [transactions] in
            let sections = Self.makeSections(from: transactions)
            guard Task.isCancelled == false else { return }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.sections = sections
                self.isLoading = false
            }
        }
    }

    private func scheduleUndoReset() {
        undoResetWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.pendingUndoTransaction = nil
            self?.undoResetWorkItem = nil
        }

        undoResetWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: workItem)
    }
}
