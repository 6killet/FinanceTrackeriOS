import SwiftUI

@main
struct FinanceTrackerApp: App {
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
