import ActivityKit
import Foundation

final class DayCloseLiveActivityService {
    private enum Keys {
        static let startMinuteOffset = "liveActivity.dayClose.startMinuteOffset"
        static let scheduledDay = "liveActivity.dayClose.scheduledDay"
        static let startedDay = "liveActivity.dayClose.startedDay"
    }

    private let transactionStore: TransactionStore
    private let userProfileRepository: UserProfileRepository
    private let appSettingsRepository: AppSettingsRepository
    private var launchTask: Task<Void, Never>?
    private var endTask: Task<Void, Never>?
    private var isLiveActivityEnabled: Bool { false }

    init(
        transactionStore: TransactionStore,
        userProfileRepository: UserProfileRepository,
        appSettingsRepository: AppSettingsRepository
    ) {
        self.transactionStore = transactionStore
        self.userProfileRepository = userProfileRepository
        self.appSettingsRepository = appSettingsRepository
    }

    func appBecameActive(now: Date = Date()) {
        disableLiveActivity()
    }

    func transactionsChanged(now: Date = Date()) {
        disableLiveActivity()
    }

    func handle(url: URL, now: Date = Date()) -> Bool {
        guard url.scheme == "iggu", url.host == "live-activity" else { return false }

        switch url.path {
        case "/add-entry":
            Task {
                await endAllActivities()
            }
            return true
        case "/no-spend":
            markNoSpendToday(now: now)
            Task {
                await endAllActivities()
            }
            return true
        default:
            return false
        }
    }

    private func disableLiveActivity() {
        launchTask?.cancel()
        launchTask = nil
        endTask?.cancel()
        endTask = nil
        Task {
            await endAllActivities()
        }
    }

    private func scheduleIfNeeded(now: Date) {
        guard isLiveActivityEnabled else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let calendar = calendar()
        guard hasEntry(on: now, calendar: calendar) == false else { return }

        let todayKey = dayKey(for: now, calendar: calendar)
        if appSettingsRepository.getValue(for: Keys.startedDay) == todayKey {
            return
        }

        let startDate = startDate(for: now, calendar: calendar)
        let midnight = nextMidnight(after: now, calendar: calendar)
        guard now < midnight else { return }

        launchTask?.cancel()

        if now >= startDate {
            startActivity(now: now, midnight: midnight, calendar: calendar)
            return
        }

        launchTask = Task { [weak self] in
            let delay = max(startDate.timeIntervalSince(now), 0)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard Task.isCancelled == false else { return }
            self?.startIfStillNeeded(now: Date())
        }
    }

    private func startIfStillNeeded(now: Date) {
        let calendar = calendar()
        guard hasEntry(on: now, calendar: calendar) == false else { return }
        startActivity(now: now, midnight: nextMidnight(after: now, calendar: calendar), calendar: calendar)
    }

    private func startActivity(
        now: Date,
        midnight: Date,
        calendar: Calendar
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        guard Activity<DayCloseActivityAttributes>.activities.isEmpty else { return }

        let todayKey = dayKey(for: now, calendar: calendar)
        let mode = userMode(now: now, calendar: calendar)
        let phrase = phrase(for: mode)
        let attributes = DayCloseActivityAttributes(
            id: UUID(),
            mode: mode,
            languageRawValue: currentAppLanguage().rawValue,
            phrase: phrase,
            startedAt: now
        )
        let state = DayCloseActivityAttributes.ContentState(endsAt: midnight)

        do {
            _ = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: midnight),
                pushType: nil
            )
            appSettingsRepository.saveValue(todayKey, for: Keys.startedDay)
            scheduleEnd(at: midnight, now: now)
        } catch {
            assertionFailure("Failed to start day close Live Activity: \(error)")
        }
    }

    private func scheduleEnd(at midnight: Date, now: Date) {
        endTask?.cancel()
        endTask = Task { [weak self] in
            let delay = max(midnight.timeIntervalSince(now), 0)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard Task.isCancelled == false else { return }
            await self?.endAllActivities()
        }
    }

    private func endExpiredActivities(now: Date) {
        let calendar = calendar()
        let todayStart = calendar.startOfDay(for: now)

        Task {
            for activity in Activity<DayCloseActivityAttributes>.activities where activity.content.state.endsAt <= now || activity.attributes.startedAt < todayStart {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func endAllActivities() async {
        for activity in Activity<DayCloseActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func markNoSpendToday(now: Date) {
        let calendar = calendar()
        guard hasEntry(on: now, calendar: calendar) == false else { return }

        let category = noSpendCategory()
        let transaction = Transaction(
            type: .expense,
            amount: 0,
            currencyCode: userProfileRepository.get().baseCurrency,
            category: category,
            note: localized("live_activity.no_spend_marker"),
            createdAt: now
        )
        transactionStore.add(transaction)
    }

    private func noSpendCategory() -> Category {
        let categoryName = localized("live_activity.no_spend_marker")
        if let existing = transactionStore.categories.first(where: { $0.name == categoryName }) {
            return existing
        }

        let category = Category(name: categoryName, icon: "checkmark.circle.fill", colorHex: "#16A34A")
        transactionStore.addCategory(category)
        return category
    }

    private func userMode(now: Date, calendar: Calendar) -> DayCloseActivityAttributes.Mode {
        let historicalStreak = streakBefore(day: now, calendar: calendar)
        guard let lastActivityDate = historicalStreak.lastActivityDate else {
            return .inactive
        }

        let daysSinceActivity = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: lastActivityDate),
            to: calendar.startOfDay(for: now)
        ).day ?? 0

        if daysSinceActivity == 1, historicalStreak.currentCount > 0 {
            return .active
        }

        if (2...3).contains(daysSinceActivity) {
            return .recovery
        }

        return .inactive
    }

    private func phrase(for mode: DayCloseActivityAttributes.Mode) -> String {
        localized("live_activity.phrase.\(mode.rawValue).\(Int.random(in: 1...10))")
    }

    private func localized(_ key: String) -> String {
        AppLocalizer.localized(key, language: currentAppLanguage(), fallback: key)
    }

    private func currentAppLanguage() -> AppLanguage {
        let settings = appSettingsRepository.get()
        return AppLanguage.make(rawValue: settings.appLanguageRawValue)
    }

    private func startDate(for now: Date, calendar: Calendar) -> Date {
        let todayKey = dayKey(for: now, calendar: calendar)
        if appSettingsRepository.getValue(for: Keys.scheduledDay) != todayKey {
            appSettingsRepository.saveValue(todayKey, for: Keys.scheduledDay)
            appSettingsRepository.saveValue(String(Int.random(in: 0...60)), for: Keys.startMinuteOffset)
        }

        let minuteOffset = Int(appSettingsRepository.getValue(for: Keys.startMinuteOffset) ?? "") ?? 0
        let dayStart = calendar.startOfDay(for: now)
        let base = calendar.date(bySettingHour: 22, minute: 30, second: 0, of: dayStart) ?? now
        return calendar.date(byAdding: .minute, value: minuteOffset, to: base) ?? base
    }

    private func hasEntry(on day: Date, calendar: Calendar) -> Bool {
        activeTransactions.contains { calendar.isDate($0.occurredAt, inSameDayAs: day) }
    }

    private func streakBefore(day: Date, calendar: Calendar) -> Streak {
        let dayStart = calendar.startOfDay(for: day)
        let uniqueDays = Set(
            activeTransactions
                .map { calendar.startOfDay(for: $0.occurredAt) }
                .filter { $0 < dayStart }
        ).sorted()
        let calculator = StreakCalculator(calendar: calendar)

        return uniqueDays.reduce(Streak()) { current, day in
            calculator.updateStreak(current: current, newTransactionDate: day)
        }
    }

    private var activeTransactions: [Transaction] {
        transactionStore.transactions.filter { $0.deletedAt == nil }
    }

    private func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: userProfileRepository.get().timezoneIdentifier) ?? .current
        return calendar
    }

    private func nextMidnight(after date: Date, calendar: Calendar) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? date
    }

    private func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

}
