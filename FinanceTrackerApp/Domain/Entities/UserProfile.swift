import Foundation

struct UserProfile: Identifiable, Equatable {
    let id: UUID
    let createdAt: Date
    let updatedAt: Date
    let language: String
    let timezoneIdentifier: String
    let baseCurrency: String
    let onboardingCompleted: Bool
    let remindersEnabled: Bool
}
