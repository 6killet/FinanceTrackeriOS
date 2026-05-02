import Foundation

struct Streak: Equatable, Hashable {
    let currentCount: Int
    let lastActivityDate: Date?
    let pictureLevel: Int
    let pictureActiveDayKeys: Set<String>

    init(
        currentCount: Int = 0,
        lastActivityDate: Date? = nil,
        pictureLevel: Int = 0,
        pictureActiveDayKeys: Set<String> = []
    ) {
        self.currentCount = currentCount
        self.lastActivityDate = lastActivityDate
        self.pictureLevel = max(pictureLevel, pictureActiveDayKeys.count)
        self.pictureActiveDayKeys = pictureActiveDayKeys
    }

    var isEarnedToday: Bool {
        guard let lastActivityDate else { return false }
        return Calendar.current.isDateInToday(lastActivityDate)
    }

    static func pictureDayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}
