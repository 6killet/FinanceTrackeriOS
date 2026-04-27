import Foundation

struct MockLocalStore {
    let user: UserProfile
    let categories: [Category]
    let todaySummary: DailySummary
    let streak: Streak
    let transactions: [Transaction]
    let motivationalMessage: String

    static let preview: MockLocalStore = {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        let food = Category(
            id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA") ?? UUID(),
            name: "Food",
            icon: "fork.knife",
            colorHex: "#F4A261"
        )
        let transport = Category(
            id: UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB") ?? UUID(),
            name: "Transport",
            icon: "car.fill",
            colorHex: "#457B9D"
        )
        let shopping = Category(
            id: UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC") ?? UUID(),
            name: "Shopping",
            icon: "bag.fill",
            colorHex: "#E76F51"
        )
        let salary = Category(
            id: UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD") ?? UUID(),
            name: "Salary",
            icon: "banknote.fill",
            colorHex: "#2A9D8F"
        )
        let other = Category(
            id: UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE") ?? UUID(),
            name: "Other",
            icon: "tag",
            colorHex: "#6D597A"
        )

        let transactions = [
            Transaction(
                id: UUID(),
                type: .expense,
                amount: 4.5,
                category: food,
                note: "Coffee",
                createdAt: calendar.date(byAdding: .hour, value: 9, to: today) ?? now
            ),
            Transaction(
                id: UUID(),
                type: .expense,
                amount: 12,
                category: transport,
                note: "Taxi",
                createdAt: calendar.date(byAdding: .hour, value: 13, to: today) ?? now
            ),
            Transaction(
                id: UUID(),
                type: .income,
                amount: 250,
                category: salary,
                note: "Freelance",
                createdAt: calendar.date(byAdding: .day, value: -1, to: today) ?? now
            ),
            Transaction(
                id: UUID(),
                type: .expense,
                amount: 19.9,
                category: shopping,
                note: "Supplies",
                createdAt: calendar.date(byAdding: .day, value: -2, to: today) ?? now
            ),
            Transaction(
                id: UUID(),
                type: .expense,
                amount: 7.25,
                category: other,
                note: "Snack",
                createdAt: calendar.date(byAdding: .day, value: -3, to: today) ?? now
            )
        ].sorted { $0.createdAt > $1.createdAt }

        let summaryBuilder = DailySummaryBuilder()
        let todayTransactions = transactions.filter { calendar.isDateInToday($0.createdAt) }
        let streak = makeStreak(from: transactions, calendar: calendar)

        return MockLocalStore(
            user: UserProfile(
                id: UUID(uuidString: "11111111-1111-1111-1111-111111111111") ?? UUID(),
                createdAt: now,
                updatedAt: now,
                language: "english",
                timezoneIdentifier: TimeZone.current.identifier,
                baseCurrency: "USD",
                onboardingCompleted: true,
                remindersEnabled: false
            ),
            categories: [food, transport, shopping, salary, other],
            todaySummary: summaryBuilder.makeSummary(from: todayTransactions),
            streak: streak,
            transactions: transactions,
            motivationalMessage: "Ready to log today."
        )
    }()

    private static func makeStreak(from transactions: [Transaction], calendar: Calendar) -> Streak {
        let calculator = StreakCalculator(calendar: calendar)
        let orderedDays = Set(transactions.map { calendar.startOfDay(for: $0.createdAt) }).sorted()

        return orderedDays.reduce(Streak()) { current, day in
            calculator.updateStreak(current: current, newTransactionDate: day)
        }
    }
}
