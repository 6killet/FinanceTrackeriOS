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

final class HistoryViewModel: ObservableObject {
    @Published private(set) var sections: [HistoryDaySection]
    @Published private(set) var isLoading = false
    @Published private(set) var pendingUndoTransaction: Transaction?
    private var transactions: [Transaction]
    private let store: TransactionStore
    private var cancellables: Set<AnyCancellable> = []
    private var undoResetWorkItem: DispatchWorkItem?
    private var sectionBuildTask: Task<Void, Never>?

    init(container: DependencyContainer) {
        self.store = container.transactionStore
        self.transactions = container.transactionStore.transactions.filter { $0.deletedAt == nil }
        self.sections = []
        rebuildSections(using: transactions)

        store.$transactions
            .receive(on: RunLoop.main)
            .sink { [weak self] transactions in
                guard let self else { return }
                self.transactions = transactions.filter { $0.deletedAt == nil }
                self.rebuildSections(using: self.transactions)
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
