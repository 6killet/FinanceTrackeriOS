import Foundation

struct StreakCalculator {
    private let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    func updateStreak(current: Streak, newTransactionDate: Date) -> Streak {
        let pictureActiveDayKeys = current.pictureActiveDayKeys.union([
            Streak.pictureDayKey(for: newTransactionDate, calendar: calendar)
        ])

        guard let lastActivityDate = current.lastActivityDate else {
            return Streak(
                currentCount: 1,
                lastActivityDate: newTransactionDate,
                pictureLevel: max(current.pictureLevel, pictureActiveDayKeys.count),
                pictureActiveDayKeys: pictureActiveDayKeys
            )
        }

        if calendar.isDate(lastActivityDate, inSameDayAs: newTransactionDate) {
            return Streak(
                currentCount: current.currentCount,
                lastActivityDate: current.lastActivityDate,
                pictureLevel: max(current.pictureLevel, pictureActiveDayKeys.count),
                pictureActiveDayKeys: pictureActiveDayKeys
            )
        }

        let lastDay = calendar.startOfDay(for: lastActivityDate)
        let newDay = calendar.startOfDay(for: newTransactionDate)
        let dayDifference = calendar.dateComponents([.day], from: lastDay, to: newDay).day ?? 0

        if dayDifference == 1 {
            return Streak(
                currentCount: current.currentCount + 1,
                lastActivityDate: newTransactionDate,
                pictureLevel: max(current.pictureLevel, pictureActiveDayKeys.count),
                pictureActiveDayKeys: pictureActiveDayKeys
            )
        }

        return Streak(
            currentCount: 1,
            lastActivityDate: newTransactionDate,
            pictureLevel: max(current.pictureLevel, pictureActiveDayKeys.count),
            pictureActiveDayKeys: pictureActiveDayKeys
        )
    }
}
