import Foundation
import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    static func make(rawValue: String) -> AppThemeMode {
        AppThemeMode(rawValue: rawValue) ?? .system
    }
}

struct PersistedAppSettings: Equatable {
    let appLanguageRawValue: String
    let appThemeModeRawValue: String
    let homeStreakStyleRawValue: String
    let adminModeEnabled: Bool
    let mockDataEnabled: Bool
    let activeCurrencies: [String]
    let keepsCategoryPickerExpanded: Bool
    let accountsEnabled: Bool
    let quickEntryAutoOpenEnabled: Bool

    init(
        appLanguageRawValue: String,
        appThemeModeRawValue: String,
        homeStreakStyleRawValue: String,
        adminModeEnabled: Bool,
        mockDataEnabled: Bool,
        activeCurrencies: [String],
        keepsCategoryPickerExpanded: Bool,
        accountsEnabled: Bool = false,
        quickEntryAutoOpenEnabled: Bool = true
    ) {
        self.appLanguageRawValue = appLanguageRawValue
        self.appThemeModeRawValue = appThemeModeRawValue
        self.homeStreakStyleRawValue = homeStreakStyleRawValue
        self.adminModeEnabled = adminModeEnabled
        self.mockDataEnabled = mockDataEnabled
        self.activeCurrencies = activeCurrencies
        self.keepsCategoryPickerExpanded = keepsCategoryPickerExpanded
        self.accountsEnabled = accountsEnabled
        self.quickEntryAutoOpenEnabled = quickEntryAutoOpenEnabled
    }
}
