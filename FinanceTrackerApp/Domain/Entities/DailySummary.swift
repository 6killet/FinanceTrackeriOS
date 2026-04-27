import Foundation

struct DailySummary: Equatable, Hashable {
    let date: Date
    let expenseTotal: Decimal
    let incomeTotal: Decimal
    let transactionsCount: Int

    init(
        date: Date,
        expenseTotal: Decimal = 0,
        incomeTotal: Decimal = 0,
        transactionsCount: Int = 0
    ) {
        self.date = date
        self.expenseTotal = expenseTotal
        self.incomeTotal = incomeTotal
        self.transactionsCount = transactionsCount
    }

    var expenseTotalMinorUnits: Int {
        NSDecimalNumber(decimal: (expenseTotal * Decimal(100)).rounded(scale: 0)).intValue
    }

    var incomeTotalMinorUnits: Int {
        NSDecimalNumber(decimal: (incomeTotal * Decimal(100)).rounded(scale: 0)).intValue
    }

    var balanceMinorUnits: Int {
        incomeTotalMinorUnits - expenseTotalMinorUnits
    }
}

private extension Decimal {
    func rounded(scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }
}
