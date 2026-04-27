import Foundation

struct Streak: Equatable, Hashable {
    let currentCount: Int
    let lastActivityDate: Date?

    init(
        currentCount: Int = 0,
        lastActivityDate: Date? = nil
    ) {
        self.currentCount = currentCount
        self.lastActivityDate = lastActivityDate
    }

    var isEarnedToday: Bool {
        guard let lastActivityDate else { return false }
        return Calendar.current.isDateInToday(lastActivityDate)
    }
}
