import ActivityKit
import Foundation

struct DayCloseActivityAttributes: ActivityAttributes {
    enum Mode: String, Codable, Hashable {
        case active
        case recovery
        case inactive
    }

    struct ContentState: Codable, Hashable {
        let endsAt: Date
    }

    let id: UUID
    let mode: Mode
    let languageRawValue: String
    let phrase: String
    let startedAt: Date
}
