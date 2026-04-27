import Foundation

enum AppScreen: Hashable {
    case home
    case history
    case overview
    case proAnalysis
    case management
    case analytics
    case cashFlow
    case categories
    case charts
    case wallets
    case budgets
    case character
    case settings

    static let analyzeScreens: [AppScreen] = [
        .overview,
        .history
    ]

    var isAnalyzeScreen: Bool {
        switch self {
        case .overview, .history:
            return true
        case .management, .analytics, .cashFlow, .categories, .charts, .wallets, .budgets, .home, .character, .settings:
            return false
        case .proAnalysis:
            return false
        }
    }

    var isManagementScreen: Bool {
        switch self {
        case .management, .analytics, .categories, .wallets, .budgets:
            return true
        case .home, .history, .overview, .proAnalysis, .cashFlow, .charts, .character, .settings:
            return false
        }
    }
}
