import Foundation
import FirebaseAnalytics

final class LocalAnalyticsStore {
    private enum Keys {
        static let events = "analytics.events"
    }

    private let repository: AppSettingsRepository
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let accessQueue = DispatchQueue(label: "FinanceTrackerApp.LocalAnalyticsStore")
    private let maxStoredEvents = 500

    init(repository: AppSettingsRepository) {
        self.repository = repository

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    func track(_ name: String, metadata: [String: String] = [:]) {
        let event = AnalyticsEvent(name: name, metadata: metadata)
        logToFirebase(name: name, metadata: metadata)

        accessQueue.sync {
            var events = loadEvents()
            events.append(event)

            if events.count > maxStoredEvents {
                events = Array(events.suffix(maxStoredEvents))
            }

            save(events)
        }
    }

    func trackOnce(_ name: String, metadata: [String: String] = [:]) {
        accessQueue.sync {
            var events = loadEvents()
            guard events.contains(where: { $0.name == name }) == false else { return }

            events.append(AnalyticsEvent(name: name, metadata: metadata))
            logToFirebase(name: name, metadata: metadata)

            if events.count > maxStoredEvents {
                events = Array(events.suffix(maxStoredEvents))
            }

            save(events)
        }
    }

    func getEvents() -> [AnalyticsEvent] {
        accessQueue.sync {
            loadEvents().sorted { $0.createdAt > $1.createdAt }
        }
    }

    func clearEvents() {
        accessQueue.sync {
            repository.saveValue(nil, for: Keys.events)
        }
    }

    private func loadEvents() -> [AnalyticsEvent] {
        guard let rawValue = repository.getValue(for: Keys.events), rawValue.isEmpty == false else {
            return []
        }

        guard let data = rawValue.data(using: .utf8) else {
            return []
        }

        return (try? decoder.decode([AnalyticsEvent].self, from: data)) ?? []
    }

    private func save(_ events: [AnalyticsEvent]) {
        guard let data = try? encoder.encode(events),
              let rawValue = String(data: data, encoding: .utf8) else {
            return
        }

        repository.saveValue(rawValue, for: Keys.events)
    }

    private func logToFirebase(name: String, metadata: [String: String]) {
        FirebaseBootstrap.configureIfNeeded()
        Analytics.logEvent(name, parameters: metadata)
    }
}
