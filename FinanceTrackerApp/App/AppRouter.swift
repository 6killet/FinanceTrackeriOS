import Foundation

final class AppRouter: ObservableObject {
    @Published var selectedScreen: AppScreen = .home
    @Published var homeQuickAddTrigger = UUID()
    @Published var homeQuickAddKindRequest: HomeQuickAddKindRequest?
    @Published private(set) var lastAnalyzeScreen: AppScreen = .history
    @Published private(set) var lastManagementScreen: AppScreen = .management

    func open(_ screen: AppScreen) {
        selectedScreen = screen

        if AppScreen.analyzeScreens.contains(screen) {
            lastAnalyzeScreen = screen
        }

        if screen.isManagementScreen {
            lastManagementScreen = screen
        }
    }

    func openLastAnalyzeScreen() {
        open(lastAnalyzeScreen)
    }

    func resetLastAnalyzeScreenToHistory() {
        lastAnalyzeScreen = .history
    }

    func openNextAnalyzeScreen() {
        let currentScreen = selectedScreen.isAnalyzeScreen ? selectedScreen : lastAnalyzeScreen
        guard let currentIndex = AppScreen.analyzeScreens.firstIndex(of: currentScreen) else {
            open(.overview)
            return
        }

        let nextIndex = AppScreen.analyzeScreens.index(after: currentIndex)
        open(AppScreen.analyzeScreens[nextIndex == AppScreen.analyzeScreens.endIndex ? 0 : nextIndex])
    }

    func openLastManagementScreen() {
        open(lastManagementScreen)
    }

    func triggerPrimaryAction() {
        selectedScreen = .home
        homeQuickAddTrigger = UUID()
    }

    func triggerPrimaryAction(kind: QuickTransactionKind) {
        selectedScreen = .home
        homeQuickAddKindRequest = HomeQuickAddKindRequest(kind: kind, source: .holdAndDrag)
    }
}

enum HomeQuickAddSource {
    case standard
    case holdAndDrag
}

struct HomeQuickAddKindRequest {
    let id = UUID()
    let kind: QuickTransactionKind
    let source: HomeQuickAddSource
}
