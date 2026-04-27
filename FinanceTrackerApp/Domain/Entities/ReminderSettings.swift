import Foundation

struct ReminderSettings: Equatable, Hashable {
    let isEnabled: Bool
    let preferredTime: Date?
}
