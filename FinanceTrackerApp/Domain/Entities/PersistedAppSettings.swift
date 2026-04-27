import Foundation

struct PersistedAppSettings: Equatable {
    let appLanguageRawValue: String
    let homeStreakStyleRawValue: String
    let adminModeEnabled: Bool
    let mockDataEnabled: Bool
    let activeCurrencies: [String]

    init(
        appLanguageRawValue: String,
        homeStreakStyleRawValue: String,
        adminModeEnabled: Bool,
        mockDataEnabled: Bool,
        activeCurrencies: [String]
    ) {
        self.appLanguageRawValue = appLanguageRawValue
        self.homeStreakStyleRawValue = homeStreakStyleRawValue
        self.adminModeEnabled = adminModeEnabled
        self.mockDataEnabled = mockDataEnabled
        self.activeCurrencies = activeCurrencies
    }
}
