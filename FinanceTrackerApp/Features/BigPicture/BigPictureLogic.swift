import SwiftUI

private func currentStreakCount(from transactions: [Transaction], now: Date) -> Int {
    let calendar = Calendar.current
    let uniqueDays = Set(transactions.map { calendar.startOfDay(for: $0.occurredAt) }).sorted()
    let streakCalculator = StreakCalculator()
    let historicalStreak = uniqueDays.reduce(Streak()) { current, day in
        streakCalculator.updateStreak(current: current, newTransactionDate: day)
    }

    guard let lastActivityDate = historicalStreak.lastActivityDate else { return 0 }

    let today = calendar.startOfDay(for: now)
    let lastDay = calendar.startOfDay(for: lastActivityDate)
    let daysSinceLastActivity = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0

    return daysSinceLastActivity <= 1 ? historicalStreak.currentCount : 0
}

enum BigPictureResizeAxisLock: Equatable {
    case horizontal
    case vertical
    case diagonal
}

enum BigPictureWidgetCatalog {
    static func defaultItems(
        visibleKinds: [BigPictureWidgetKind] = BigPictureWidgetKind.allCases,
        streakCount: Int = 7
    ) -> [BigPictureWidgetItem] {
        let visibleSet = Set(visibleKinds)
        let hasAdditionalCards = visibleKinds.contains { kind in
            kind != .character && kind != .streak
        }
        let streakSize: BigPictureWidgetSize = hasAdditionalCards ? .small : .wide

        return [
            BigPictureWidgetItem(id: "character", kind: .character, size: .large, order: 0, page: 0, isUnlocked: visibleSet.contains(.character)),
            BigPictureWidgetItem(id: "streak", kind: .streak, size: streakSize, order: 1, page: 0, isUnlocked: visibleSet.contains(.streak)),
            BigPictureWidgetItem(id: "spend-today", kind: .spendToday, size: .small, order: order(for: .spendToday, in: visibleKinds, fallback: 2), page: 0, isUnlocked: visibleSet.contains(.spendToday)),
            BigPictureWidgetItem(id: "activity", kind: .activity, size: .small, order: order(for: .activity, in: visibleKinds, fallback: 3), page: 0, isUnlocked: visibleSet.contains(.activity)),
            BigPictureWidgetItem(id: "top-categories", kind: .topCategories, size: .tall, order: order(for: .topCategories, in: visibleKinds, fallback: 4), page: 0, isUnlocked: visibleSet.contains(.topCategories)),
            BigPictureWidgetItem(id: "month-cash-flow", kind: .monthCashFlow, size: .tall, order: order(for: .monthCashFlow, in: visibleKinds, fallback: 5), page: 0, isUnlocked: visibleSet.contains(.monthCashFlow)),
            BigPictureWidgetItem(id: "discipline", kind: .burnRate, size: .small, order: order(for: .burnRate, in: visibleKinds, fallback: 6), page: 0, isUnlocked: visibleSet.contains(.burnRate)),
            BigPictureWidgetItem(id: "stability", kind: .stability, size: .small, order: order(for: .stability, in: visibleKinds, fallback: 7), page: 0, isUnlocked: visibleSet.contains(.stability)),
            BigPictureWidgetItem(id: "active-days", kind: .activeDays, size: .small, order: order(for: .activeDays, in: visibleKinds, fallback: 8), page: 0, isUnlocked: visibleSet.contains(.activeDays)),
            BigPictureWidgetItem(id: "pattern-day", kind: .alertInsight, size: .small, order: order(for: .alertInsight, in: visibleKinds, fallback: 9), page: 0, isUnlocked: visibleSet.contains(.alertInsight)),
            BigPictureWidgetItem(id: "vs-yesterday", kind: .vsYesterday, size: .small, order: order(for: .vsYesterday, in: visibleKinds, fallback: 10), page: 0, isUnlocked: visibleSet.contains(.vsYesterday)),
            BigPictureWidgetItem(id: "trend", kind: .trend, size: .wide, order: order(for: .trend, in: visibleKinds, fallback: 11), page: 0, isUnlocked: visibleSet.contains(.trend))
        ]
    }

    static func visibleKinds(for transactions: [Transaction], now: Date, pictureLevel: Int? = nil) -> [BigPictureWidgetKind] {
        visibleKinds(for: transactions, now: now, pictureLevel: pictureLevel, forceAllUnlocked: false)
    }

    static func visibleKinds(for transactions: [Transaction], now: Date, pictureLevel: Int? = nil, forceAllUnlocked: Bool) -> [BigPictureWidgetKind] {
        if forceAllUnlocked {
            return BigPictureWidgetKind.allCases
        }

        let metrics = BigPictureUnlockMetrics.make(transactions: transactions, now: now, pictureLevel: pictureLevel)
        let baseKinds: [BigPictureWidgetKind] = [.character, .streak]
        let additionalKinds = BigPictureWidgetKind.unlockableCases
            .filter { isUnlocked($0, metrics: metrics) }
            .sorted { lhs, rhs in
                let lhsDay = unlockThreshold(for: lhs)
                let rhsDay = unlockThreshold(for: rhs)

                if lhsDay == rhsDay {
                    return fallbackOrder(for: lhs) < fallbackOrder(for: rhs)
                }

                return lhsDay < rhsDay
            }

        return baseKinds + additionalKinds
    }

    static func unlockThreshold(for kind: BigPictureWidgetKind) -> Int {
        switch kind {
        case .character:
            return 0
        case .streak:
            return 0
        case .spendToday:
            return 1
        case .activity:
            return 2
        case .topCategories:
            return 3
        case .monthCashFlow:
            return 4
        case .burnRate:
            return 5
        case .stability:
            return 6
        case .activeDays:
            return 7
        case .alertInsight:
            return 8
        case .vsYesterday:
            return 9
        case .trend:
            return 10
        }
    }

    private static func isUnlocked(_ kind: BigPictureWidgetKind, metrics: BigPictureUnlockMetrics) -> Bool {
        guard metrics.pictureLevel >= unlockThreshold(for: kind) else { return false }

        switch kind {
        case .character, .streak:
            return true
        case .spendToday:
            return metrics.expenseTransactionsCount >= 1
        case .activity:
            return metrics.totalTransactionsCount >= 2
        case .topCategories:
            return metrics.expenseTransactionsWithCategoriesCount >= 3
        case .monthCashFlow:
            return metrics.incomeTransactionsCount >= 1 || metrics.expenseTransactionsCount >= 3
        case .burnRate:
            return metrics.totalTransactionsCount >= 5
        case .stability:
            return metrics.activeDaysCount >= 3
        case .activeDays:
            return metrics.daysWithAtLeastTwoTransactionsCount >= 2
        case .alertInsight:
            return metrics.totalTransactionsCount >= 8
        case .vsYesterday:
            return metrics.daysWithExpenseDataCount >= 2
        case .trend:
            return metrics.activeDaysCount >= 5 && metrics.elapsedDaysSinceFirstTransaction >= 7
        }
    }

    private static func order(for kind: BigPictureWidgetKind, in visibleKinds: [BigPictureWidgetKind], fallback: Int) -> Int {
        if let index = visibleKinds.firstIndex(of: kind) {
            return index
        }

        return fallback
    }

    private static func fallbackOrder(for kind: BigPictureWidgetKind) -> Int {
        switch kind {
        case .character: return 0
        case .streak: return 1
        case .spendToday: return 2
        case .activity: return 3
        case .topCategories: return 4
        case .monthCashFlow: return 5
        case .burnRate: return 6
        case .stability: return 7
        case .activeDays: return 8
        case .alertInsight: return 9
        case .vsYesterday: return 10
        case .trend: return 11
        }
    }

    static func currentStreak(from transactions: [Transaction], now: Date) -> Int {
        let activeTransactions = transactions.filter { $0.deletedAt == nil }
        return currentStreakCount(from: activeTransactions, now: now)
    }

    static func pictureLevel(from transactions: [Transaction]) -> Int {
        Set(transactions.filter { $0.deletedAt == nil }.map { Calendar.current.startOfDay(for: $0.occurredAt) }).count
    }
}

struct BigPictureWidgetItem: Identifiable, Equatable {
    let id: String
    let kind: BigPictureWidgetKind
    var size: BigPictureWidgetSize
    var order: Int
    var page: Int
    var isUnlocked: Bool
}

enum BigPictureWidgetKind: String, CaseIterable, Hashable {
    case character
    case burnRate
    case spendToday
    case topCategories
    case alertInsight
    case vsYesterday
    case activity
    case streak
    case monthCashFlow
    case stability
    case activeDays
    case trend

    static var unlockableCases: [BigPictureWidgetKind] {
        [
            .spendToday,
            .activity,
            .topCategories,
            .monthCashFlow,
            .burnRate,
            .stability,
            .activeDays,
            .alertInsight,
            .vsYesterday,
            .trend
        ]
    }
}

private struct BigPictureUnlockMetrics {
    let streakCount: Int
    let pictureLevel: Int
    let totalTransactionsCount: Int
    let expenseTransactionsCount: Int
    let expenseTransactionsWithCategoriesCount: Int
    let incomeTransactionsCount: Int
    let activeDaysCount: Int
    let daysWithAtLeastTwoTransactionsCount: Int
    let daysWithExpenseDataCount: Int
    let elapsedDaysSinceFirstTransaction: Int

    static func make(transactions: [Transaction], now: Date, pictureLevel: Int? = nil) -> BigPictureUnlockMetrics {
        let calendar = Calendar.current
        let activeTransactions = transactions.filter { $0.deletedAt == nil }
        let groupedByDay = Dictionary(grouping: activeTransactions) { transaction in
            calendar.startOfDay(for: transaction.occurredAt)
        }
        let expenseTransactions = activeTransactions.filter { $0.type == .expense }
        let incomeTransactions = activeTransactions.filter { $0.type == .income }
        let streakCount = BigPictureWidgetCatalog.currentStreak(from: activeTransactions, now: now)
        let resolvedPictureLevel = max(pictureLevel ?? 0, groupedByDay.count)
        let firstTransactionDate = activeTransactions.map(\.occurredAt).min()
        let elapsedDaysSinceFirstTransaction: Int

        if let firstTransactionDate {
            let firstDay = calendar.startOfDay(for: firstTransactionDate)
            let currentDay = calendar.startOfDay(for: now)
            elapsedDaysSinceFirstTransaction = calendar.dateComponents([.day], from: firstDay, to: currentDay).day ?? 0
        } else {
            elapsedDaysSinceFirstTransaction = 0
        }

        return BigPictureUnlockMetrics(
            streakCount: streakCount,
            pictureLevel: resolvedPictureLevel,
            totalTransactionsCount: activeTransactions.count,
            expenseTransactionsCount: expenseTransactions.count,
            expenseTransactionsWithCategoriesCount: expenseTransactions.filter { $0.category.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }.count,
            incomeTransactionsCount: incomeTransactions.count,
            activeDaysCount: groupedByDay.count,
            daysWithAtLeastTwoTransactionsCount: groupedByDay.values.filter { $0.count >= 2 }.count,
            daysWithExpenseDataCount: groupedByDay.values.filter { dayTransactions in
                dayTransactions.contains(where: { $0.type == .expense })
            }.count,
            elapsedDaysSinceFirstTransaction: elapsedDaysSinceFirstTransaction
        )
    }
}

enum BigPictureWidgetSize: CaseIterable, Equatable {
    case small
    case wide
    case tall
    case large

    var columnSpan: Int {
        switch self {
        case .small, .tall: return 1
        case .wide, .large: return 2
        }
    }

    var rowSpan: Int {
        switch self {
        case .small, .wide: return 1
        case .tall, .large: return 2
        }
    }

    var next: BigPictureWidgetSize {
        switch self {
        case .small: return .wide
        case .wide: return .tall
        case .tall: return .large
        case .large: return .small
        }
    }

    var symbolName: String {
        switch self {
        case .small: return "rectangle.grid.1x2"
        case .wide: return "rectangle.split.2x1"
        case .tall: return "rectangle.split.1x2"
        case .large: return "square.grid.2x2"
        }
    }

    func height(for cellHeight: CGFloat, spacing: CGFloat) -> CGFloat {
        (CGFloat(rowSpan) * cellHeight) + (CGFloat(rowSpan - 1) * spacing)
    }
}

enum BigPictureCategoryKind {
    case coffee
    case food
    case transport
    case subscriptions
    case shopping
    case salary
    case general

    var systemImage: String {
        switch self {
        case .coffee: return "cup.and.saucer.fill"
        case .food: return "fork.knife"
        case .transport: return "car.fill"
        case .subscriptions: return "repeat.circle.fill"
        case .shopping: return "bag.fill"
        case .salary: return "banknote.fill"
        case .general: return "circle.fill"
        }
    }

    static func make(rawName: String) -> BigPictureCategoryKind {
        let lowered = rawName.lowercased()
        if lowered.contains("coffee") || lowered.contains("коф") { return .coffee }
        if lowered.contains("food") || lowered.contains("еда") { return .food }
        if lowered.contains("transport") || lowered.contains("транспорт") || lowered.contains("fuel") || lowered.contains("бенз") { return .transport }
        if lowered.contains("subscription") || lowered.contains("подпис") { return .subscriptions }
        if lowered.contains("shop") || lowered.contains("покуп") { return .shopping }
        if lowered.contains("salary") || lowered.contains("зарп") { return .salary }
        return .general
    }
}

struct BigPictureSnapshot {
    struct CategorySpend {
        let title: String
        let amountText: String
        let total: Int
        let kind: BigPictureCategoryKind
        let colorHex: String
    }

    let characterText: String
    let scoreText: String
    let characterScore: Int
    let characterShowsProgress: Bool
    let characterGradient: [Color]
    let characterScale: CGFloat
    let characterTilt: Double
    let burnRateValue: String
    let burnRateText: String
    let burnRateBackground: Color
    let spendTodayValue: String
    let spendTodayText: String
    let spendTodayBackground: Color
    let spendTodayForeground: Color
    let topExpenseCategories: [CategorySpend]
    let alertText: String
    let alertBackground: Color
    let vsYesterdayValue: String
    let vsYesterdayText: String
    let vsYesterdayBackground: Color
    let activityValue: String
    let activityText: String
    let activityBackground: Color
    let activityForeground: Color
    let monthIncomeValue: String
    let monthExpenseValue: String
    let monthCashFlowValue: String
    let monthCashFlowText: String
    let monthCashFlowBackground: Color
    let disciplineValue: String
    let disciplineText: String
    let disciplineBackground: Color
    let disciplineForeground: Color
    let stabilityValue: String
    let stabilityText: String
    let stabilityBackground: Color
    let stabilityForeground: Color
    let activeDaysValue: String
    let activeDaysText: String
    let activeDaysBackground: Color
    let activeDaysForeground: Color
    let patternText: String
    let patternBackground: Color
    let trendText: String
    let trendBackground: Color
    let streakCount: Int
    let streakText: String
    let streakDetail: String
    let streakBackground: Color

    static func make(
        transactions: [Transaction],
        categories: [Category],
        copy: AppCopy,
        now: Date,
        baseCurrencyCode: String = "USD",
        convertMinorUnits: ((Int, String, String) -> Int)? = nil
    ) -> BigPictureSnapshot {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart
        let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) ?? now

        let activeTransactions = transactions.filter { $0.deletedAt == nil }
        let currencyCode = baseCurrencyCode
        let categoryLookup = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let appDayNumber = appDayNumber(from: activeTransactions, now: now, calendar: calendar)
        let igguScore = igguScore(from: activeTransactions, now: now, calendar: calendar)

        func normalizedMinorUnits(for transaction: Transaction) -> Int {
            let sourceCurrency = transaction.currency
            guard let convertMinorUnits else {
                return transaction.amountMinorUnits
            }

            return convertMinorUnits(transaction.amountMinorUnits, sourceCurrency, baseCurrencyCode)
        }

        let todayTransactions = activeTransactions.filter { $0.occurredAt >= todayStart }
        let yesterdayTransactions = activeTransactions.filter { $0.occurredAt >= yesterdayStart && $0.occurredAt < todayStart }
        let lastThirtyDays = activeTransactions.filter { $0.occurredAt >= thirtyDaysAgo }
        let lastThirtyFiveDayStart = calendar.date(byAdding: .day, value: -34, to: todayStart) ?? todayStart
        let lastThirtyFiveDayTransactions = activeTransactions.filter { $0.occurredAt >= lastThirtyFiveDayStart }

        let todayExpenses = todayTransactions.filter { $0.type == .expense }
        let yesterdayExpenses = yesterdayTransactions.filter { $0.type == .expense }
        let lastThirtyDayExpenses = lastThirtyDays.filter { $0.type == .expense }

        let todayExpenseTotal = todayExpenses.reduce(0) { $0 + normalizedMinorUnits(for: $1) }
        let yesterdayExpenseTotal = yesterdayExpenses.reduce(0) { $0 + normalizedMinorUnits(for: $1) }
        let averageDailyExpense = max(lastThirtyDayExpenses.reduce(0) { $0 + normalizedMinorUnits(for: $1) } / 30, 1)
        let todayTransactionCount = todayTransactions.count
        let averageEntriesPerDay = activeTransactions.isEmpty ? 0 : Double(activeTransactions.count) / Double(max(BigPictureUnlockMetrics.make(transactions: activeTransactions, now: now).activeDaysCount, 1))
        let streakCount = currentStreakCount(from: activeTransactions, now: now)
        let unlockMetrics = BigPictureUnlockMetrics.make(transactions: activeTransactions, now: now)

        let burnRate = Double(todayExpenseTotal) / Double(max(averageDailyExpense, 1))
        let burnState = BigPictureBurnState.make(rate: burnRate)
        let spendState = BigPictureSpendState.make(todayExpense: todayExpenseTotal, averageDailyExpense: averageDailyExpense)
        let compareState = BigPictureCompareState.make(today: todayExpenseTotal, yesterday: yesterdayExpenseTotal)
        let activityState = BigPictureActivityLevel.make(todayTransactionCount: todayTransactionCount)
        let characterState = BigPictureCharacterState.make(score: igguScore)
        let currentMonthIncome = lastThirtyFiveDayTransactions
            .filter { $0.type == .income }
            .reduce(0) { $0 + normalizedMinorUnits(for: $1) }
        let currentMonthExpenseTotal = lastThirtyFiveDayTransactions
            .filter { $0.type == .expense }
            .reduce(0) { $0 + normalizedMinorUnits(for: $1) }
        let currentMonthCashFlow = currentMonthIncome - currentMonthExpenseTotal
        let monthCashFlowState = BigPictureMonthCashFlowState.make(balance: currentMonthCashFlow)
        let disciplineState = BigPictureDisciplineState.make(
            streakCount: streakCount,
            activeDaysCount: unlockMetrics.activeDaysCount,
            averageEntriesPerActiveDay: averageEntriesPerDay
        )
        let stabilityState = BigPictureStabilityState.make(transactions: activeTransactions, today: todayStart, calendar: calendar)
        let activeDaysState = BigPictureActiveDaysState.make(transactions: activeTransactions, today: todayStart, calendar: calendar)
        let patternState = BigPicturePatternState.make(transactions: activeTransactions, calendar: calendar)
        let trendState = BigPictureTrendState.make(transactions: activeTransactions, today: todayStart, calendar: calendar)

        let topCategories = Dictionary(grouping: lastThirtyDayExpenses, by: \.categoryID)
            .map { categoryID, group in
                let total = group.reduce(0) { $0 + normalizedMinorUnits(for: $1) }
                let rawName = categoryLookup[categoryID]?.name ?? copy.generalCategory
                let kind = BigPictureCategoryKind.make(rawName: rawName)
                return CategorySpend(
                    title: copy.localizedCategoryName(rawName),
                    amountText: compactAmountText(total, currency: currencyCode, includeSign: false),
                    total: total,
                    kind: kind,
                    colorHex: categoryLookup[categoryID]?.colorHex ?? "#6D597A"
                )
            }
            .sorted { lhs, rhs in
                if lhs.total == rhs.total { return lhs.title < rhs.title }
                return lhs.total > rhs.total
            }

        let alertState = BigPictureAlertState.make(
            todayExpenses: todayExpenses,
            topCategories: topCategories,
            todayExpenseTotal: todayExpenseTotal,
            averageDailyExpense: averageDailyExpense
        )
        let streakState = BigPictureStreakState.make(streakCount: streakCount, hasTodayEntry: !todayTransactions.isEmpty)

        return BigPictureSnapshot(
            characterText: appDayNumber <= 1 ? copy.igguRatingIntroText : copy.characterPulseText(characterState),
            scoreText: copy.bigPictureScoreText(igguScore),
            characterScore: igguScore,
            characterShowsProgress: appDayNumber >= 2,
            characterGradient: characterState.gradient,
            characterScale: characterState.scale,
            characterTilt: characterState.tilt,
            burnRateValue: String(format: "%.1fx", burnRate),
            burnRateText: copy.burnRateText(burnState),
            burnRateBackground: burnState.background,
            spendTodayValue: compactAmountText(-todayExpenseTotal, currency: currencyCode, includeSign: true),
            spendTodayText: copy.spendTodayText(spendState),
            spendTodayBackground: spendState.background,
            spendTodayForeground: spendState.foreground,
            topExpenseCategories: Array(topCategories.prefix(3)),
            alertText: copy.alertText(alertState),
            alertBackground: alertState.background,
            vsYesterdayValue: compactAmountText(todayExpenseTotal - yesterdayExpenseTotal, currency: currencyCode, includeSign: true),
            vsYesterdayText: copy.vsYesterdayText(compareState),
            vsYesterdayBackground: compareState.background,
            activityValue: "\(todayTransactionCount)",
            activityText: copy.activityText(activityState),
            activityBackground: activityState.background,
            activityForeground: activityState.foreground,
            monthIncomeValue: cashFlowAmountText(currentMonthIncome, currency: currencyCode, includeSign: false),
            monthExpenseValue: cashFlowAmountText(-currentMonthExpenseTotal, currency: currencyCode, includeSign: true),
            monthCashFlowValue: cashFlowAmountText(currentMonthCashFlow, currency: currencyCode, includeSign: true),
            monthCashFlowText: copy.monthCashFlowText(monthCashFlowState),
            monthCashFlowBackground: monthCashFlowState.background,
            disciplineValue: copy.disciplineValue(disciplineState),
            disciplineText: copy.disciplineText(disciplineState),
            disciplineBackground: Color.white.opacity(0.84),
            disciplineForeground: Color(red: 0.14, green: 0.18, blue: 0.24),
            stabilityValue: copy.stabilityValue(stabilityState.qualifyingDaysCount),
            stabilityText: copy.stabilityText(stabilityState),
            stabilityBackground: Color.white.opacity(0.84),
            stabilityForeground: Color(red: 0.14, green: 0.18, blue: 0.24),
            activeDaysValue: copy.activeDaysValue(activeDaysState.qualifyingStreak),
            activeDaysText: copy.activeDaysText(activeDaysState),
            activeDaysBackground: activeDaysState.background,
            activeDaysForeground: activeDaysState.foreground,
            patternText: copy.patternText(patternState),
            patternBackground: AppPalette.purple,
            trendText: copy.trendText(trendState),
            trendBackground: AppPalette.purple,
            streakCount: streakCount,
            streakText: copy.streakPulseText(streakState),
            streakDetail: copy.bigPictureStreakDetail(streakCount),
            streakBackground: streakState.background
        )
    }

    private static func compactAmountText(_ minorUnits: Int, currency: String, includeSign: Bool) -> String {
        let absoluteValue = Double(abs(minorUnits)) / 100
        let prefix = includeSign ? (minorUnits >= 0 ? "+" : "-") : ""
        let numberText: String

        switch absoluteValue {
        case 1_000_000...:
            numberText = String(format: "%.1fM", absoluteValue / 1_000_000)
        case 1_000...:
            numberText = String(format: "%.1fK", absoluteValue / 1_000)
        default:
            numberText = CurrencyFormatter.string(for: abs(minorUnits), currencyCode: currency)
        }

        return prefix + numberText
    }

    private static func cashFlowAmountText(_ minorUnits: Int, currency: String, includeSign: Bool) -> String {
        let absoluteValue = Double(abs(minorUnits)) / 100
        let prefix = includeSign ? (minorUnits >= 0 ? "+" : "-") : ""
        let numberText: String

        switch absoluteValue {
        case 1_000_000...:
            numberText = String(format: "%.1fM %@", absoluteValue / 1_000_000, currency)
        case 1_000...:
            numberText = String(format: "%.1fK %@", absoluteValue / 1_000, currency)
        default:
            numberText = String(format: "%.2f %@", absoluteValue, currency)
        }

        return prefix + numberText
    }

    private static func appDayNumber(from transactions: [Transaction], now: Date, calendar: Calendar) -> Int {
        guard let firstTransactionDate = transactions.map(\.occurredAt).min() else { return 1 }
        let firstDay = calendar.startOfDay(for: firstTransactionDate)
        let currentDay = calendar.startOfDay(for: now)
        let elapsedDays = calendar.dateComponents([.day], from: firstDay, to: currentDay).day ?? 0
        return max(elapsedDays + 1, 1)
    }

    private static func igguScore(from transactions: [Transaction], now: Date, calendar: Calendar) -> Int {
        let appDay = appDayNumber(from: transactions, now: now, calendar: calendar)
        guard appDay >= 3 else { return 100 }
        guard let firstTransactionDate = transactions.map(\.occurredAt).min() else { return 100 }

        let firstDay = calendar.startOfDay(for: firstTransactionDate)
        let groupedByDay = Dictionary(grouping: transactions) { transaction in
            calendar.startOfDay(for: transaction.occurredAt)
        }

        var score = 100
        var badDayOrdinal = 0

        for dayOffset in 1..<appDay {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: firstDay) else { continue }
            let dayStart = calendar.startOfDay(for: day)
            let entriesCount = groupedByDay[dayStart]?.count ?? 0

            if entriesCount >= 2 {
                continue
            }

            badDayOrdinal += 1
            score -= largeDailyDrop(for: badDayOrdinal)

            if score <= 9 {
                return 9
            }
        }

        return max(score, 9)
    }

    private static func largeDailyDrop(for badDayOrdinal: Int) -> Int {
        let largeDrops = [8, 12, 9, 10, 7, 11, 6, 9, 10, 9]
        let index = min(max(badDayOrdinal - 1, 0), largeDrops.count - 1)
        return largeDrops[index]
    }
}

enum BigPictureCharacterState {
    case flyingAway
    case gatherUp
    case okay
    case underControl
    case master

    var gradient: [Color] {
        switch self {
        case .flyingAway: return [AppPalette.redStart, AppPalette.redEnd]
        case .gatherUp: return [AppPalette.redEnd, AppPalette.orangeStart]
        case .okay: return [AppPalette.orangeStart, AppPalette.orangeEnd]
        case .underControl: return [AppPalette.orangeEnd, AppPalette.greenStart]
        case .master: return [AppPalette.greenStart, AppPalette.greenEnd]
        }
    }

    var scale: CGFloat {
        switch self {
        case .flyingAway: return 0.92
        case .gatherUp: return 0.96
        case .okay: return 1.0
        case .underControl: return 1.03
        case .master: return 1.07
        }
    }

    var tilt: Double {
        switch self {
        case .flyingAway: return -8
        case .gatherUp: return -4
        case .okay: return 0
        case .underControl: return 4
        case .master: return 7
        }
    }

    static func make(score: Int) -> BigPictureCharacterState {
        switch score {
        case ..<25: return .flyingAway
        case 25..<50: return .gatherUp
        case 50..<75: return .okay
        case 75..<100: return .underControl
        default: return .master
        }
    }
}

enum BigPictureBurnState {
    case quiet
    case warming
    case tooFast

    var background: Color {
        switch self {
        case .quiet: return AppPalette.green
        case .warming: return AppPalette.orange
        case .tooFast: return AppPalette.red
        }
    }

    static func make(rate: Double) -> BigPictureBurnState {
        if rate < 0.6 { return .quiet }
        if rate < 1.2 { return .warming }
        return .tooFast
    }
}

enum BigPictureSpendState {
    case calm
    case normal
    case hot

    var background: Color {
        switch self {
        case .calm: return Color.white.opacity(0.88)
        case .normal: return AppPalette.orangeEnd
        case .hot: return AppPalette.red
        }
    }

    var foreground: Color {
        switch self {
        case .calm: return Color(red: 0.14, green: 0.18, blue: 0.24)
        case .normal, .hot: return .white
        }
    }

    static func make(todayExpense: Int, averageDailyExpense: Int) -> BigPictureSpendState {
        let ratio = Double(todayExpense) / Double(max(averageDailyExpense, 1))
        if ratio < 0.55 { return .calm }
        if ratio < 1.15 { return .normal }
        return .hot
    }
}

enum BigPictureCompareState {
    case better
    case same
    case worse

    var background: Color {
        switch self {
        case .better: return AppPalette.green
        case .same: return AppPalette.orange
        case .worse: return AppPalette.red
        }
    }

    static func make(today: Int, yesterday: Int) -> BigPictureCompareState {
        if today < yesterday { return .better }
        if today > yesterday { return .worse }
        return .same
    }
}

enum BigPictureActivityLevel {
    case calm
    case steady
    case strong

    var background: Color {
        switch self {
        case .calm: return AppPalette.red
        case .steady: return AppPalette.orange
        case .strong: return AppPalette.green
        }
    }

    var foreground: Color {
        .white
    }

    static func make(todayTransactionCount: Int) -> BigPictureActivityLevel {
        if todayTransactionCount >= 4 { return .strong }
        if todayTransactionCount >= 2 { return .steady }
        return .calm
    }
}

enum BigPictureMonthCashFlowState {
    case positive
    case balanced
    case negative

    var background: Color {
        switch self {
        case .positive: return AppPalette.green
        case .balanced: return AppPalette.orange
        case .negative: return AppPalette.red
        }
    }

    static func make(balance: Int) -> BigPictureMonthCashFlowState {
        if balance > 0 { return .positive }
        if balance < 0 { return .negative }
        return .balanced
    }
}

enum BigPictureAlertState {
    case coffee
    case speed
    case tinyExpenses
    case steady

    var background: Color {
        switch self {
        case .coffee: return AppPalette.orange
        case .speed: return AppPalette.red
        case .tinyExpenses: return AppPalette.orangeEnd
        case .steady: return AppPalette.green
        }
    }

    static func make(
        todayExpenses: [Transaction],
        topCategories: [BigPictureSnapshot.CategorySpend],
        todayExpenseTotal: Int,
        averageDailyExpense: Int
    ) -> BigPictureAlertState {
        let smallExpensesCount = todayExpenses.filter { $0.amountMinorUnits <= 30_000 }.count
        if topCategories.first?.kind == .coffee { return .coffee }
        if todayExpenseTotal > averageDailyExpense * 14 / 10 { return .speed }
        if smallExpensesCount >= 3 { return .tinyExpenses }
        return .steady
    }
}

enum BigPictureStreakState {
    case risk
    case holding
    case habit

    var background: Color {
        switch self {
        case .risk: return AppPalette.red
        case .holding: return AppPalette.orange
        case .habit: return AppPalette.orange
        }
    }

    static func make(streakCount: Int, hasTodayEntry: Bool) -> BigPictureStreakState {
        if !hasTodayEntry { return .risk }
        if streakCount >= 5 { return .habit }
        return .holding
    }
}

enum BigPictureDisciplineState {
    case weak
    case normal
    case strong

    var background: Color {
        switch self {
        case .weak: return AppPalette.red
        case .normal: return AppPalette.orange
        case .strong: return AppPalette.green
        }
    }

    static func make(streakCount: Int, activeDaysCount: Int, averageEntriesPerActiveDay: Double) -> BigPictureDisciplineState {
        if streakCount >= 14, activeDaysCount >= 7, averageEntriesPerActiveDay >= 3 {
            return .strong
        }

        if streakCount >= 7, activeDaysCount >= 4, averageEntriesPerActiveDay >= 2 {
            return .normal
        }

        return .weak
    }
}

enum BigPictureStabilityState {
    case weak(qualifyingDaysCount: Int)
    case close(qualifyingDaysCount: Int)
    case holding(qualifyingDaysCount: Int)

    var qualifyingDaysCount: Int {
        switch self {
        case .weak(let count), .close(let count), .holding(let count): return count
        }
    }

    var background: Color {
        switch self {
        case .weak: return AppPalette.red
        case .close: return AppPalette.orange
        case .holding: return AppPalette.green
        }
    }

    var foreground: Color {
        .white
    }

    static func make(transactions: [Transaction], today: Date, calendar: Calendar) -> BigPictureStabilityState {
        let recentDays = (0..<6).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let grouped = Dictionary(grouping: transactions, by: { calendar.startOfDay(for: $0.occurredAt) })
        let qualifyingDaysCount = recentDays.filter {
            let day = calendar.startOfDay(for: $0)
            return (grouped[day]?.count ?? 0) > 1
        }.count

        if qualifyingDaysCount >= 5 { return .holding(qualifyingDaysCount: qualifyingDaysCount) }
        if qualifyingDaysCount >= 3 { return .close(qualifyingDaysCount: qualifyingDaysCount) }
        return .weak(qualifyingDaysCount: qualifyingDaysCount)
    }
}

enum BigPictureActiveDaysState {
    case starting(qualifyingStreak: Int)
    case building(qualifyingStreak: Int)
    case controlling(qualifyingStreak: Int)

    var qualifyingStreak: Int {
        switch self {
        case .starting(let streak), .building(let streak), .controlling(let streak): return streak
        }
    }

    var background: Color {
        switch self {
        case .starting: return AppPalette.red
        case .building: return AppPalette.orange
        case .controlling: return AppPalette.green
        }
    }

    var foreground: Color {
        .white
    }

    static func make(transactions: [Transaction], today: Date, calendar: Calendar) -> BigPictureActiveDaysState {
        let grouped = Dictionary(grouping: transactions, by: { calendar.startOfDay(for: $0.occurredAt) })
        var streak = 0
        var cursor = today

        while let count = grouped[cursor]?.count, count >= 2 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }

        if streak >= 3 { return .controlling(qualifyingStreak: streak) }
        if streak >= 1 { return .building(qualifyingStreak: streak) }
        return .starting(qualifyingStreak: streak)
    }
}

enum BigPicturePatternState {
    case morning
    case afternoon
    case evening
    case night

    var background: Color {
        switch self {
        case .morning: return AppPalette.green
        case .afternoon: return AppPalette.orange
        case .evening: return AppPalette.orangeEnd
        case .night: return AppPalette.red
        }
    }

    static func make(transactions: [Transaction], calendar: Calendar) -> BigPicturePatternState {
        let sourceTransactions = transactions.contains(where: { $0.type == .expense })
            ? transactions.filter { $0.type == .expense }
            : transactions

        let bucketTotals = sourceTransactions.reduce(into: [BigPicturePatternState: Int]()) { partialResult, transaction in
            let hour = calendar.component(.hour, from: transaction.occurredAt)
            let bucket: BigPicturePatternState

            switch hour {
            case 6..<12:
                bucket = .morning
            case 12..<18:
                bucket = .afternoon
            case 18..<24:
                bucket = .evening
            default:
                bucket = .night
            }

            partialResult[bucket, default: 0] += 1
        }

        let fallbackOrder: [BigPicturePatternState] = [.morning, .afternoon, .evening, .night]
        return fallbackOrder.max { lhs, rhs in
            let lhsValue = bucketTotals[lhs, default: 0]
            let rhsValue = bucketTotals[rhs, default: 0]

            if lhsValue == rhsValue {
                return fallbackOrder.firstIndex(of: lhs)! > fallbackOrder.firstIndex(of: rhs)!
            }

            return lhsValue < rhsValue
        } ?? .morning
    }
}

enum BigPictureTrendState {
    case improving
    case stable
    case rising

    var background: Color {
        switch self {
        case .improving: return AppPalette.green
        case .stable: return AppPalette.orange
        case .rising: return AppPalette.red
        }
    }

    static func make(transactions: [Transaction], today: Date, calendar: Calendar) -> BigPictureTrendState {
        let recentStart = calendar.date(byAdding: .day, value: -2, to: today) ?? today
        let previousEnd = calendar.date(byAdding: .day, value: -1, to: recentStart) ?? recentStart
        let previousStart = calendar.date(byAdding: .day, value: -2, to: previousEnd) ?? previousEnd

        let recent = transactions.filter { transaction in
            let day = calendar.startOfDay(for: transaction.occurredAt)
            return day >= recentStart && day <= today
        }
        let previous = transactions.filter { transaction in
            let day = calendar.startOfDay(for: transaction.occurredAt)
            return day >= previousStart && day <= previousEnd
        }

        let recentActiveDays = Set(recent.map { calendar.startOfDay(for: $0.occurredAt) }).count
        let previousActiveDays = Set(previous.map { calendar.startOfDay(for: $0.occurredAt) }).count

        if recent.count > previous.count || recentActiveDays > previousActiveDays {
            return .improving
        }

        if recent.count < previous.count || recentActiveDays < previousActiveDays {
            return .rising
        }

        return .stable
    }
}
