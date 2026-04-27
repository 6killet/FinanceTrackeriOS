import Foundation

struct AnalyticsEvent: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let createdAt: Date
    let metadata: [String: String]

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.metadata = metadata
    }
}
