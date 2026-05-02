import Foundation
import UserNotifications

final class NotificationService {
    private enum Keys {
        static let dailyMinuteOffset = "notifications.dailyMinuteOffset"
        static let lateMinuteOffset = "notifications.lateMinuteOffset"
        static let recoveryMinuteOffset = "notifications.recoveryMinuteOffset"
        static let recoveryLateMinuteOffset = "notifications.recoveryLateMinuteOffset"
        static let inactiveMinuteOffset = "notifications.inactiveMinuteOffset"
        static let inactiveLateMinuteOffset = "notifications.inactiveLateMinuteOffset"
        static let lastWinProgressDay = "notifications.lastWinProgressDay"
    }

    private let center: UNUserNotificationCenter
    private let transactionStore: TransactionStore
    private let userProfileRepository: UserProfileRepository
    private let appSettingsRepository: AppSettingsRepository
    private var observedTransactions: [Transaction]

    init(
        transactionStore: TransactionStore,
        userProfileRepository: UserProfileRepository,
        appSettingsRepository: AppSettingsRepository,
        center: UNUserNotificationCenter = .current()
    ) {
        self.transactionStore = transactionStore
        self.userProfileRepository = userProfileRepository
        self.appSettingsRepository = appSettingsRepository
        self.center = center
        self.observedTransactions = transactionStore.transactions.filter { $0.deletedAt == nil }
        self.center.delegate = LocalNotificationDelegate.shared
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                assertionFailure("Failed to request notification authorization: \(error)")
                return false
            }
        @unknown default:
            return false
        }
    }

    func notificationAuthorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }

    func syncOnLaunch(now: Date = Date()) async {
        observedTransactions = activeTransactions()
        await refreshScheduledNotifications(now: now)
    }

    func syncAfterTransactionsChanged(now: Date = Date()) async {
        let previousTransactions = observedTransactions
        let currentTransactions = activeTransactions()
        observedTransactions = currentTransactions

        await refreshScheduledNotifications(now: now)

        guard let winEvent = makeWinProgressEvent(
            previousTransactions: previousTransactions,
            currentTransactions: currentTransactions,
            now: now
        ) else {
            return
        }

        await sendWinProgressIfAllowed(
            event: winEvent,
            previousTransactions: previousTransactions,
            currentTransactions: currentTransactions,
            now: now
        )
    }

    func refreshScheduledNotifications(now: Date = Date()) async {
        let profile = userProfileRepository.get()
        let managedIdentifiers = managedNotificationIdentifiers(from: now)

        guard profile.remindersEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: managedIdentifiers)
            return
        }

        guard await requestAuthorizationIfNeeded() else {
            center.removePendingNotificationRequests(withIdentifiers: managedIdentifiers)
            return
        }

        center.removePendingNotificationRequests(withIdentifiers: managedIdentifiers)

        let transactions = activeTransactions()
        let language = currentAppLanguage()
        let calendar = makeCalendar(timezoneIdentifier: profile.timezoneIdentifier)
        let dailyOffset = storedMinuteOffset(for: Keys.dailyMinuteOffset, range: 121)
        let lateOffset = storedMinuteOffset(for: Keys.lateMinuteOffset, range: 181)
        let recoveryOffset = storedMinuteOffset(for: Keys.recoveryMinuteOffset, range: 121)
        let recoveryLateOffset = storedMinuteOffset(for: Keys.recoveryLateMinuteOffset, range: 181)
        let inactiveOffset = storedMinuteOffset(for: Keys.inactiveMinuteOffset, range: 121)
        let inactiveLateOffset = storedMinuteOffset(for: Keys.inactiveLateMinuteOffset, range: 181)

        for dayOffset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now)) else { continue }
            guard hasEntry(on: day, transactions: transactions, calendar: calendar) == false else { continue }

            let seed = dayKey(for: day, calendar: calendar).hashValue
            switch notificationUserState(for: day, transactions: transactions, calendar: calendar) {
            case .active:
                let streakCount = streakCountBefore(day: day, transactions: transactions, calendar: calendar)
                let dailyDate = scheduledDate(
                    for: day,
                    hour: 10,
                    minute: 30,
                    minuteOffset: dailyOffset,
                    calendar: calendar
                )
                let lateDate = scheduledDate(
                    for: day,
                    hour: 18,
                    minuteOffset: lateOffset,
                    calendar: calendar
                )

                if dailyDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .dailySave, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.dailySave, seed: seed),
                        body: language.copy.notificationBody(.dailySave, seed: seed),
                        at: dailyDate,
                        calendar: calendar
                    )
                }

                if lateDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .latePressure, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.latePressure, seed: seed, streakCount: streakCount),
                        body: language.copy.notificationBody(.latePressure, seed: seed, streakCount: streakCount),
                        at: lateDate,
                        calendar: calendar
                    )
                }
            case .recovery:
                let recoveryDate = scheduledDate(
                    for: day,
                    hour: 10,
                    minute: 30,
                    minuteOffset: recoveryOffset,
                    calendar: calendar
                )
                let recoveryLateDate = scheduledDate(
                    for: day,
                    hour: 18,
                    minuteOffset: recoveryLateOffset,
                    calendar: calendar
                )

                if recoveryDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .recoveryDaily, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.recoveryDaily, seed: seed),
                        body: language.copy.notificationBody(.recoveryDaily, seed: seed),
                        at: recoveryDate,
                        calendar: calendar
                    )
                }

                if recoveryLateDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .recoveryLate, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.recoveryLate, seed: seed),
                        body: language.copy.notificationBody(.recoveryLate, seed: seed),
                        at: recoveryLateDate,
                        calendar: calendar
                    )
                }
            case .inactive:
                let inactiveDate = scheduledDate(
                    for: day,
                    hour: 10,
                    minute: 30,
                    minuteOffset: inactiveOffset,
                    calendar: calendar
                )
                let inactiveLateDate = scheduledDate(
                    for: day,
                    hour: 18,
                    minuteOffset: inactiveLateOffset,
                    calendar: calendar
                )

                if inactiveDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .inactiveDaily, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.inactiveDaily, seed: seed),
                        body: language.copy.notificationBody(.inactiveDaily, seed: seed),
                        at: inactiveDate,
                        calendar: calendar
                    )
                }

                if inactiveLateDate > now {
                    await scheduleNotification(
                        identifier: identifier(for: .inactiveLate, day: day, calendar: calendar),
                        title: language.copy.notificationTitle(.inactiveLate, seed: seed),
                        body: language.copy.notificationBody(.inactiveLate, seed: seed),
                        at: inactiveLateDate,
                        calendar: calendar
                    )
                }
            }
        }
    }

    private func activeTransactions() -> [Transaction] {
        transactionStore.transactions.filter { $0.deletedAt == nil }
    }

    private func currentAppLanguage() -> AppLanguage {
        let settings = appSettingsRepository.get()
        return AppLanguage.make(rawValue: settings.appLanguageRawValue)
    }

    private func notificationSettings() async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings)
            }
        }
    }

    private func managedNotificationIdentifiers(from now: Date) -> [String] {
        let profile = userProfileRepository.get()
        let calendar = makeCalendar(timezoneIdentifier: profile.timezoneIdentifier)
        let start = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now

        return (-1..<8).flatMap { offset -> [String] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return [] }
            return [
                identifier(for: .dailySave, day: day, calendar: calendar),
                identifier(for: .latePressure, day: day, calendar: calendar),
                identifier(for: .recoveryDaily, day: day, calendar: calendar),
                identifier(for: .recoveryLate, day: day, calendar: calendar),
                identifier(for: .inactiveDaily, day: day, calendar: calendar),
                identifier(for: .inactiveLate, day: day, calendar: calendar),
                identifier(for: .winProgress, day: day, calendar: calendar)
            ]
        }
    }

    private func makeCalendar(timezoneIdentifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezoneIdentifier) ?? .current
        return calendar
    }

    private func storedMinuteOffset(for key: String, range: Int) -> Int {
        if let rawValue = appSettingsRepository.getValue(for: key), let storedValue = Int(rawValue), (0..<range).contains(storedValue) {
            return storedValue
        }

        let newValue = Int.random(in: 0..<range)
        appSettingsRepository.saveValue(String(newValue), for: key)
        return newValue
    }

    private func scheduledDate(for day: Date, hour: Int, minute: Int = 0, minuteOffset: Int, calendar: Calendar) -> Date {
        let totalMinutes = minute + minuteOffset
        let resolvedMinute = totalMinutes % 60
        let hourOffset = totalMinutes / 60
        let resolvedHour = hour + hourOffset
        return calendar.date(
            bySettingHour: resolvedHour,
            minute: resolvedMinute,
            second: 0,
            of: day
        ) ?? day
    }

    private func hasEntry(on day: Date, transactions: [Transaction], calendar: Calendar) -> Bool {
        transactions.contains { calendar.isDate($0.occurredAt, inSameDayAs: day) }
    }

    private func notificationUserState(
        for day: Date,
        transactions: [Transaction],
        calendar: Calendar
    ) -> AppNotificationUserState {
        let dayStart = calendar.startOfDay(for: day)
        let historicalTransactions = transactions.filter { calendar.startOfDay(for: $0.occurredAt) < dayStart }
        let historicalStreak = streak(from: historicalTransactions, calendar: calendar)

        guard let lastActivityDate = historicalStreak.lastActivityDate else {
            return .inactive
        }

        let lastActivityDay = calendar.startOfDay(for: lastActivityDate)
        let daysSinceLastActivity = calendar.dateComponents([.day], from: lastActivityDay, to: dayStart).day ?? 0

        if daysSinceLastActivity == 1, historicalStreak.currentCount > 0 {
            return .active
        }

        if (2...3).contains(daysSinceLastActivity) {
            return .recovery
        }

        return .inactive
    }

    private func streakCountBefore(day: Date, transactions: [Transaction], calendar: Calendar) -> Int {
        let dayStart = calendar.startOfDay(for: day)
        let historicalTransactions = transactions.filter { calendar.startOfDay(for: $0.occurredAt) < dayStart }
        return streak(from: historicalTransactions, calendar: calendar).currentCount
    }

    private func scheduleNotification(
        identifier: String,
        title: String,
        body: String,
        at date: Date,
        calendar: Calendar
    ) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        do {
            try await center.add(request)
        } catch {
            assertionFailure("Failed to schedule notification: \(error)")
        }
    }

    private func makeWinProgressEvent(
        previousTransactions: [Transaction],
        currentTransactions: [Transaction],
        now: Date
    ) -> AppNotificationWinEvent? {
        let profile = userProfileRepository.get()
        let calendar = makeCalendar(timezoneIdentifier: profile.timezoneIdentifier)

        let streakMilestones = [3, 7, 14, 30]
        let previousStreak = currentStreak(from: previousTransactions, now: now, calendar: calendar)
        let currentStreak = currentStreak(from: currentTransactions, now: now, calendar: calendar)

        if let milestone = streakMilestones.first(where: { previousStreak < $0 && currentStreak >= $0 }) {
            return .streak(milestone)
        }

        let previousTodayEntries = entriesCount(on: now, transactions: previousTransactions, calendar: calendar)
        let currentTodayEntries = entriesCount(on: now, transactions: currentTransactions, calendar: calendar)

        if previousTodayEntries < 3, currentTodayEntries >= 3 {
            return .threeEntriesToday
        }

        let previousActiveDays = activeDaysInLastSevenDays(from: previousTransactions, now: now, calendar: calendar)
        let currentActiveDays = activeDaysInLastSevenDays(from: currentTransactions, now: now, calendar: calendar)

        if previousActiveDays < 3, currentActiveDays >= 3 {
            return .threeActiveDaysInSeven
        }

        return nil
    }

    private func sendWinProgressIfAllowed(
        event: AppNotificationWinEvent,
        previousTransactions: [Transaction],
        currentTransactions: [Transaction],
        now: Date
    ) async {
        let profile = userProfileRepository.get()
        let calendar = makeCalendar(timezoneIdentifier: profile.timezoneIdentifier)
        let dayKey = dayKey(for: now, calendar: calendar)

        guard appSettingsRepository.getValue(for: Keys.lastWinProgressDay) != dayKey else { return }
        guard await requestAuthorizationIfNeeded() else { return }
        guard estimatedNotificationsSentToday(
            previousTransactions: previousTransactions,
            currentTransactions: currentTransactions,
            now: now,
            calendar: calendar
        ) < 2 else {
            return
        }

        appSettingsRepository.saveValue(dayKey, for: Keys.lastWinProgressDay)

        let identifier = identifier(for: .winProgress, day: now, calendar: calendar)
        let language = currentAppLanguage()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        await scheduleNotification(
            identifier: identifier,
            title: language.copy.notificationTitle(.winProgress),
            body: language.copy.winProgressBody(event),
            at: now.addingTimeInterval(1),
            calendar: calendar
        )
    }

    private func estimatedNotificationsSentToday(
        previousTransactions: [Transaction],
        currentTransactions: [Transaction],
        now: Date,
        calendar: Calendar
    ) -> Int {
        let hadTodayEntryBeforeChange = hasEntry(on: now, transactions: previousTransactions, calendar: calendar)
        guard hadTodayEntryBeforeChange == false else { return 0 }

        let dailyDate = scheduledDate(
            for: now,
            hour: 10,
            minute: 30,
            minuteOffset: storedMinuteOffset(for: Keys.dailyMinuteOffset, range: 121),
            calendar: calendar
        )
        let lateDate = scheduledDate(
            for: now,
            hour: 18,
            minuteOffset: storedMinuteOffset(for: Keys.lateMinuteOffset, range: 181),
            calendar: calendar
        )

        if hasEntry(on: now, transactions: currentTransactions, calendar: calendar) == false {
            return 0
        }

        if now >= lateDate {
            return 2
        }

        if now >= dailyDate {
            return 1
        }

        return 0
    }

    private func currentStreak(from transactions: [Transaction], now: Date, calendar: Calendar) -> Int {
        let historicalStreak = streak(from: transactions, calendar: calendar)

        guard let lastActivityDate = historicalStreak.lastActivityDate else { return 0 }

        let today = calendar.startOfDay(for: now)
        let lastDay = calendar.startOfDay(for: lastActivityDate)
        let daysSinceLastActivity = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0

        return daysSinceLastActivity <= 1 ? historicalStreak.currentCount : 0
    }

    private func streak(from transactions: [Transaction], calendar: Calendar) -> Streak {
        let uniqueDays = Set(transactions.map { calendar.startOfDay(for: $0.occurredAt) }).sorted()
        let calculator = StreakCalculator(calendar: calendar)

        return uniqueDays.reduce(Streak()) { current, day in
            calculator.updateStreak(current: current, newTransactionDate: day)
        }
    }

    private func entriesCount(on day: Date, transactions: [Transaction], calendar: Calendar) -> Int {
        transactions.filter { calendar.isDate($0.occurredAt, inSameDayAs: day) }.count
    }

    private func activeDaysInLastSevenDays(from transactions: [Transaction], now: Date, calendar: Calendar) -> Int {
        guard let windowStart = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) else {
            return 0
        }

        return Set(
            transactions
                .map { calendar.startOfDay(for: $0.occurredAt) }
                .filter { $0 >= windowStart && $0 <= calendar.startOfDay(for: now) }
        ).count
    }

    private func identifier(for kind: AppNotificationKind, day: Date, calendar: Calendar) -> String {
        "finance_tracker.\(kind.rawValue).\(dayKey(for: day, calendar: calendar))"
    }

    private func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        return String(format: "%04d%02d%02d", year, month, day)
    }

}

private final class LocalNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LocalNotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
