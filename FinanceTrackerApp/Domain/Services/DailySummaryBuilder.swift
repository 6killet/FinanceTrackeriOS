import Foundation

struct DailySummaryBuilder {
    func makeSummary(from transactions: [Transaction]) -> DailySummary {
        let expenseTotal = transactions
            .filter { $0.type == .expense }
            .reduce(Decimal.zero) { $0 + $1.amount }

        let incomeTotal = transactions
            .filter { $0.type == .income }
            .reduce(Decimal.zero) { $0 + $1.amount }

        let summaryDate = transactions.first.map { Calendar.current.startOfDay(for: $0.createdAt) } ?? Calendar.current.startOfDay(for: Date())

        return DailySummary(
            date: summaryDate,
            expenseTotal: expenseTotal,
            incomeTotal: incomeTotal,
            transactionsCount: transactions.count
        )
    }
}
