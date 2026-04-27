import Foundation

struct StreakCalculator {
    private let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    func updateStreak(current: Streak, newTransactionDate: Date) -> Streak {
        guard let lastActivityDate = current.lastActivityDate else {
            return Streak(currentCount: 1, lastActivityDate: newTransactionDate)
        }

        if calendar.isDate(lastActivityDate, inSameDayAs: newTransactionDate) {
            return current
        }

        let lastDay = calendar.startOfDay(for: lastActivityDate)
        let newDay = calendar.startOfDay(for: newTransactionDate)
        let dayDifference = calendar.dateComponents([.day], from: lastDay, to: newDay).day ?? 0

        if dayDifference == 1 {
            return Streak(
                currentCount: current.currentCount + 1,
                lastActivityDate: newTransactionDate
            )
        }

        return Streak(currentCount: 1, lastActivityDate: newTransactionDate)
    }
}
