import SwiftUI
import FirebaseAnalytics
import FirebaseCore

@main
struct FinanceTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var environment = AppEnvironment.bootstrap()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if let launchFailure = environment.launchFailure {
                    LaunchFailureView(launchFailure: launchFailure)
                } else {
                    RootTabView()
                        .environmentObject(environment)
                        .onAppear {
#if DEBUG
                            TransactionParserDebugSmokeCheck.runIfNeeded()
#endif
                            environment.handleRootViewAppeared()
                        }
                        .onOpenURL { url in
                            environment.handleDeepLink(url)
                        }
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                environment.updateScenePhase(newPhase)
            }
            .preferredColorScheme(environment.preferredColorScheme)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseBootstrap.configureIfNeeded()
        return true
    }
}

enum FirebaseBootstrap {
    private static let lock = NSLock()

    static func configureIfNeeded() {
        lock.lock()
        defer { lock.unlock() }

        guard FirebaseApp.app() == nil else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }

#if DEBUG
        FirebaseConfiguration.shared.setLoggerLevel(.debug)
#endif
        FirebaseApp.configure()
        Analytics.setAnalyticsCollectionEnabled(true)
    }
}

private struct LaunchFailureView: View {
    let launchFailure: AppEnvironment.LaunchFailure

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppPalette.softBackgroundTop,
                    AppPalette.softBackgroundMid,
                    AppPalette.softBackgroundBottom
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.system(size: 36, weight: .black))
                    .foregroundStyle(AppPalette.red)

                Text(launchFailure.title)
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)

                Text(launchFailure.message)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.74))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }
            .padding(.horizontal, 24)
        }
    }
}
