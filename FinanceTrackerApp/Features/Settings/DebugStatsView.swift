import SwiftUI
import UIKit

struct DebugStatsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var report = DebugStatsReport.empty

    var body: some View {
        List {
            Section("Overview") {
                keyValueRow("First open date", value: report.firstOpenText)
                keyValueRow("Last open date", value: report.lastOpenText)
                keyValueRow("Total app opens", value: "\(report.totalAppOpens)")
                keyValueRow("Total transactions created", value: "\(report.totalTransactionsCreated)")
                keyValueRow("Total transactions updated", value: "\(report.totalTransactionsUpdated)")
                keyValueRow("Total transactions deleted", value: "\(report.totalTransactionsDeleted)")
                keyValueRow("Has first transaction", value: report.hasFirstTransaction ? "Yes" : "No")
                keyValueRow("Days since first open", value: "\(report.daysSinceFirstOpen)")
                keyValueRow("Active days count", value: "\(report.activeDaysCount)")
                keyValueRow("Current streak", value: "\(report.currentStreak)")
                keyValueRow("Best streak", value: "\(report.bestStreak)")
                keyValueRow("Today records count", value: "\(report.todayRecordsCount)")
                keyValueRow("Average records per active day", value: report.averageRecordsPerActiveDayText)
            }

            Section("Funnel") {
                keyValueRow("Opened app", value: yesNo(report.openedApp))
                keyValueRow("Completed onboarding", value: yesNo(report.completedOnboarding))
                keyValueRow("Created first transaction", value: yesNo(report.createdFirstTransaction))
                keyValueRow("Opened History", value: yesNo(report.openedHistory))
                keyValueRow("Opened Picture", value: yesNo(report.openedPicture))
                keyValueRow("Enabled notifications", value: yesNo(report.enabledNotifications))
            }

#if DEBUG
            Section("Supabase Sync") {
                keyValueRow("auth mode", value: environment.isAuthenticated ? "authenticated" : "guest")
                keyValueRow("sync enabled", value: yesNo(environment.isSyncEnabled))
                keyValueRow("email", value: environment.currentAuthEmail ?? "-")
                keyValueRow("user_id", value: environment.currentAuthUserId?.uuidString ?? "-")
                keyValueRow("pending transactions", value: "\(environment.container.transactionRepository.syncStatusCount(.pending))")
                keyValueRow("failed transactions", value: "\(environment.container.transactionRepository.syncStatusCount(.failed))")
                keyValueRow("last sync time", value: formattedSyncDate(environment.container.transactionSyncService?.lastSyncTime))
                keyValueRow("last sync error", value: environment.container.transactionSyncService?.lastSyncError ?? "-")

                Button(environment.container.transactionSyncService?.isSyncing == true ? "Syncing..." : "Sync Now") {
                    Task {
                        await environment.container.transactionSyncService?.syncTransactions()
                    }
                }
                .disabled(environment.isSyncEnabled == false || environment.container.transactionSyncService?.isSyncing == true)
            }
#endif

            Section("Last events") {
                if report.lastEvents.isEmpty {
                    Text("No events")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(report.lastEvents) { event in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(report.eventTimeFormatter.string(from: event.createdAt))
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Text(event.name)
                                .font(.body.weight(.semibold))

                            if let metadataText = report.metadataText(for: event) {
                                Text(metadataText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section {
                Button("Copy summary") {
                    UIPasteboard.general.string = report.summaryText
                }
            }
        }
        .navigationTitle("Debug Stats")
        .onAppear {
            reloadReport()
        }
    }

    private func reloadReport() {
        report = DebugStatsReport(
            events: environment.analyticsStore.getEvents(),
            now: Date(),
            calendar: Calendar.current
        )
    }

    private func keyValueRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }

    private func yesNo(_ value: Bool) -> String {
        value ? "Yes" : "No"
    }

    private func formattedSyncDate(_ date: Date?) -> String {
        guard let date else { return "-" }
        return DebugStatsReport.empty.eventTimeFormatter.string(from: date)
    }
}

private struct DebugStatsReport {
    static let empty = DebugStatsReport(events: [], now: Date(), calendar: Calendar.current)

    let events: [AnalyticsEvent]
    let now: Date
    let calendar: Calendar

    private let reportFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    let eventTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    private var ascendingEvents: [AnalyticsEvent] {
        events.sorted { $0.createdAt < $1.createdAt }
    }

    private func events(named name: String) -> [AnalyticsEvent] {
        ascendingEvents.filter { $0.name == name }
    }

    private var appOpenEvents: [AnalyticsEvent] {
        events(named: "app_open")
    }

    private var createdEvents: [AnalyticsEvent] {
        events(named: "transaction_added")
    }

    var firstOpenDate: Date? {
        appOpenEvents.first?.createdAt
    }

    var lastOpenDate: Date? {
        appOpenEvents.last?.createdAt
    }

    var firstOpenText: String {
        formatted(firstOpenDate)
    }

    var lastOpenText: String {
        formatted(lastOpenDate)
    }

    var totalAppOpens: Int {
        appOpenEvents.count
    }

    var totalTransactionsCreated: Int {
        createdEvents.count
    }

    var totalTransactionsUpdated: Int {
        events(named: "transaction_updated").count
    }

    var totalTransactionsDeleted: Int {
        events(named: "transaction_deleted").count
    }

    var hasFirstTransaction: Bool {
        totalTransactionsCreated > 0
    }

    var daysSinceFirstOpen: Int {
        guard let firstOpenDate else { return 0 }
        let start = calendar.startOfDay(for: firstOpenDate)
        let end = calendar.startOfDay(for: now)
        return max((calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1, 0)
    }

    var activeDays: [Date] {
        let days = Set(appOpenEvents.map { calendar.startOfDay(for: $0.createdAt) })
        return days.sorted()
    }

    var activeDaysCount: Int {
        activeDays.count
    }

    var currentStreak: Int {
        streakLength(endingAtLatestDay: true)
    }

    var bestStreak: Int {
        streakLength(endingAtLatestDay: false)
    }

    var todayRecordsCount: Int {
        createdEvents.filter { calendar.isDateInToday($0.createdAt) }.count
    }

    var averageRecordsPerActiveDayText: String {
        guard activeDaysCount > 0 else { return "0" }
        let average = Double(totalTransactionsCreated) / Double(activeDaysCount)
        return String(format: "%.1f", average)
    }

    var openedApp: Bool {
        totalAppOpens > 0
    }

    var completedOnboarding: Bool {
        events.contains { $0.name == "onboarding_completed" }
    }

    var createdFirstTransaction: Bool {
        hasFirstTransaction
    }

    var openedHistory: Bool {
        events.contains { $0.name == "history_opened" }
    }

    var openedPicture: Bool {
        events.contains { $0.name == "picture_opened" }
    }

    var enabledNotifications: Bool {
        events.contains { $0.name == "notification_permission_allowed" }
    }

    var lastEvents: [AnalyticsEvent] {
        Array(events.sorted { $0.createdAt > $1.createdAt }.prefix(20))
    }

    var summaryText: String {
        let lastEventLines = Array(events.sorted { $0.createdAt > $1.createdAt }.prefix(10)).enumerated().map { index, event in
            "\(index + 1). [\(eventTimeFormatter.string(from: event.createdAt))] \(event.name)"
        }

        return [
            "Finance Tracker Test Stats",
            "",
            "First open: \(firstOpenText)",
            "Last open: \(lastOpenText)",
            "Days since first open: \(daysSinceFirstOpen)",
            "",
            "App opens: \(totalAppOpens)",
            "Active days: \(activeDaysCount)",
            "Current streak: \(currentStreak)",
            "Best streak: \(bestStreak)",
            "",
            "Transactions created: \(totalTransactionsCreated)",
            "Transactions updated: \(totalTransactionsUpdated)",
            "Transactions deleted: \(totalTransactionsDeleted)",
            "Today records: \(todayRecordsCount)",
            "Avg records / active day: \(averageRecordsPerActiveDayText)",
            "",
            "Onboarding completed: \(completedOnboarding ? "Yes" : "No")",
            "First transaction: \(createdFirstTransaction ? "Yes" : "No")",
            "History opened: \(openedHistory ? "Yes" : "No")",
            "Picture opened: \(openedPicture ? "Yes" : "No")",
            "Notifications allowed: \(enabledNotifications ? "Yes" : "No")",
            "",
            "Last 10 events:"
        ]
        .appending(contentsOf: lastEventLines.isEmpty ? ["No events"] : lastEventLines)
        .joined(separator: "\n")
    }

    func metadataText(for event: AnalyticsEvent) -> String? {
        guard event.metadata.isEmpty == false else { return nil }

        let parts = event.metadata
            .sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value)" }

        return parts.joined(separator: ", ")
    }

    private func formatted(_ date: Date?) -> String {
        guard let date else { return "No" }
        return reportFormatter.string(from: date)
    }

    private func streakLength(endingAtLatestDay: Bool) -> Int {
        guard activeDays.isEmpty == false else { return 0 }

        var currentBest = 1
        var running = 1

        for index in 1..<activeDays.count {
            let previous = activeDays[index - 1]
            let current = activeDays[index]
            let gap = calendar.dateComponents([.day], from: previous, to: current).day ?? 0

            if gap == 1 {
                running += 1
            } else {
                currentBest = max(currentBest, running)
                running = 1
            }
        }

        currentBest = max(currentBest, running)

        guard endingAtLatestDay else { return currentBest }

        guard let latestDay = activeDays.last else { return 0 }
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today

        guard latestDay == today || latestDay == yesterday else { return 0 }
        return running
    }
}

private extension Array where Element == String {
    func appending(contentsOf items: [String]) -> [String] {
        self + items
    }
}
