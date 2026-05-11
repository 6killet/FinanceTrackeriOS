import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel: HomeViewModel
    @State private var isComposerPresented = false
    @State private var quickAddCTA = ""
    @State private var streakCardMessage = ""
    @State private var igguMessageAnimationTrigger = 0
    @State private var keyboardHeight: CGFloat = 0
    @State private var isComposerVisible = false
    @State private var composerEntranceOffset: CGFloat = -18
    @State private var isMainMenuPresented = true
    @State private var hasOpenedInitialComposer = false
    @State private var quickEntryBackgroundedAt: Date?
    @State private var quickEntryAutoOpenWorkItem: DispatchWorkItem?
    @State private var usesSelectionMode = false
    @State private var promptShimmerOffset: CGFloat = -220
    @State private var onboardingCTAAccentOpacity: CGFloat = 0.2
    @State private var onboardingCTAUnderlineScale: CGFloat = 0.88
    @State private var interfaceIntroAnimationTrigger = 0
    @State private var isInterfaceIntroTextFinished = false
    @State private var isInterfaceIntroSkipVisible = false
    @State private var hasInterfaceIntroInteractionStarted = false
    @State private var interfaceIntroPulseScale: CGFloat = 1
    @State private var parserDemoHintTrigger = 0
    @State private var isParserDemoHintVisible = false
    @State private var hasParserDemoRun = false
    @State private var isParserDemoRunning = false
    @State private var isApplyingParserDemoInput = false
    @State private var parserDemoExpectedInput: String?
    @State private var parserDemoTask: Task<Void, Never>?
    @State private var composerOnboardingStage: ComposerOnboardingStage = .first
    @State private var composerOnboardingTextTrigger = 0
    @State private var isComposerOnboardingActive = false
    @State private var isComposerOnboardingTextFinished = false
    @State private var isComposerOnboardingOKVisible = false
    @State private var composerOnboardingTask: Task<Void, Never>?
    @State private var hasInitialComposerDemoRun = false
    @State private var composerShakeTrigger = 0
    @State private var validationBannerText: String?
    @State private var validationBannerStyle: ComposerBannerStyle = .warning
    @State private var isValidationBannerVisible = false
    @State private var focusComposerWorkItem: DispatchWorkItem?
    @State private var revealComposerWorkItem: DispatchWorkItem?
    @State private var onboardingGlowTask: Task<Void, Never>?
    @State private var isAddingCategoryFromDropdown = false
    @State private var newCategoryName = ""
    @State private var newCategoryIcon = "square.grid.2x2.fill"
    @State private var newCategoryColorHex = "#2A9D8F"
    @State private var newCategoryCustomColor = Color(hex: "#2A9D8F")
    @State private var isTransactionDateEditorPresented = false
    @State private var transactionDateDraft = Date()
    @State private var savedTransactionToastText: String?
    @State private var savedTransactionToastTrigger = 0
    @State private var closesComposerAfterSavedToast = false
    @State private var closeComposerAfterToastWorkItem: DispatchWorkItem?
    @State private var composerConfirmTitleIndex = 0
    @State private var accountBalancePage = 0
    @FocusState private var isQuickInputFocused: Bool
    @FocusState private var isNewCategoryNameFocused: Bool

    private let isComposerPrimaryExperience = false

    init(viewModel: HomeViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ZStack {
            backgroundLayer

            if isComposerPrimaryExperience == false || isMainMenuPresented {
                mainContent
                    .compositingGroup()
                    .blur(radius: isComposerPresented && isMainMenuPresented == false && environment.scenePhase == .active ? 8 : 0)
                    .animation(.easeOut(duration: 0.14), value: isComposerPresented)
                    .transition(.opacity)
            }

            Color.white.opacity(isComposerPrimaryExperience ? 0 : (isComposerPresented ? 0.14 : 0))
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .allowsHitTesting(isComposerPresented && isMainMenuPresented == false && isComposerOnboardingLocked == false)
                .onTapGesture {
                    if viewModel.isRecentCategoriesExpanded {
                        dismissCategoryDropdown()
                        return
                    }

                    guard isComposerPrimaryExperience == false else {
                        openMainMenu()
                        return
                    }

                    closeComposer()
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            if isMainMenuPresented == false {
                GeometryReader { proxy in
                    VStack(spacing: 10) {
                        composerStatsRow

                        if environment.activeAccounts.isEmpty == false {
                            composerAccountMenu
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, composerTopControlsPadding(proxySafeAreaTop: proxy.safeAreaInsets.top))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(isComposerOnboardingLocked == false)
                }
            }
        }
        .overlay(alignment: .bottom) {
            GeometryReader { proxy in
                let bottomPadding = composerBottomPadding(safeAreaBottom: proxy.safeAreaInsets.bottom)

                composerPanel
                    .modifier(HomeShakeEffect(trigger: CGFloat(composerShakeTrigger)))
                    .padding(.horizontal, 18)
                    .padding(.bottom, bottomPadding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .offset(y: isComposerPresented ? composerEntranceOffset : 420)
                    .opacity(isComposerVisible && isMainMenuPresented == false ? 1 : 0)
                    .allowsHitTesting(isComposerPresented && isMainMenuPresented == false)
                    .animation(.spring(response: 0.2, dampingFraction: 0.92), value: isComposerPresented)
                    .animation(.easeOut(duration: 0.16), value: isComposerVisible)
                    .animation(.spring(response: 0.28, dampingFraction: 0.9), value: composerEntranceOffset)
                    .animation(.easeOut(duration: 0.22), value: keyboardHeight)

                if let savedTransactionToastText {
                    IgguSavedTransactionToast(
                        text: savedTransactionToastText,
                        trigger: savedTransactionToastTrigger,
                        bottomPadding: bottomPadding + composerPanelPadding
                    ) {
                        hideSavedTransactionToast()
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
                }

                if isParserDemoHintVisible {
                    parserDemoHint
                        .padding(.horizontal, 18)
                        .padding(.top, max(proxy.safeAreaInsets.top + 12, 72))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay {
            if isAddingCategoryFromDropdown {
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        Color.black.opacity(0.16)
                            .ignoresSafeArea()

                        categoryCreationOverlay
                            .padding(.horizontal, 20)
                            .padding(.bottom, categoryCreationBottomPadding(safeAreaBottom: proxy.safeAreaInsets.bottom))
                    }
                    .transition(.opacity)
                    .zIndex(10)
                }
            }
        }
        .overlay {
            if isTransactionDateEditorPresented {
                GeometryReader { proxy in
                    ZStack(alignment: .bottom) {
                        Color.black.opacity(0.16)
                            .ignoresSafeArea()

                        transactionDateEditorOverlay
                            .padding(.horizontal, 20)
                            .padding(.bottom, categoryCreationBottomPadding(safeAreaBottom: proxy.safeAreaInsets.bottom))
                    }
                    .transition(.opacity)
                    .zIndex(11)
                }
            }
        }
        .onReceive(environment.router.$homeQuickAddTrigger.dropFirst()) { _ in
            viewModel.selectKindAndContinue(.expense)
            triggerIgguMessageAnimation()
            openComposer(selectionMode: false)
        }
        .onReceive(environment.router.$homeQuickAddKindRequest.compactMap { $0 }) { request in
            viewModel.selectKindAndContinue(request.kind)
            triggerIgguMessageAnimation()
            openComposer(selectionMode: request.source == .holdAndDrag)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
            guard
                let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            else { return }

            withAnimation(keyboardAnimation(from: notification)) {
                keyboardHeight = frame.height
            }
            revealComposerEntrance()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.18)) {
                keyboardHeight = 0
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            recordQuickEntryBackgroundTransition()
            prepareForSceneTransitionAwayFromActive()
        }
        .onChange(of: environment.scenePhase) { _, newPhase in
            guard newPhase != .active else {
                restoreComposerAfterActivationIfNeeded()
                scheduleQuickEntryAutoOpenAfterActivationIfNeeded()
                return
            }

            recordQuickEntryBackgroundTransition()
            prepareForSceneTransitionAwayFromActive()
        }
        .onAppear {
            viewModel.syncActiveAccounts(environment.activeAccounts)
            viewModel.syncAvailableCurrencies(
                with: environment.activeCurrencies,
                preferredCurrency: environment.userProfile.baseCurrency
            )
            refreshQuickAddCTAIfNeeded()
            refreshStreakCardMessageIfNeeded()
            if isInitialOnboardingActive == false {
                triggerIgguMessageAnimation()
            }
            startOnboardingCTAGlowIfNeeded()
            openQuickEntryComposerOnLaunchIfNeeded()
        }
        .onChange(of: environment.activeCurrencies) { _, newCurrencies in
            viewModel.syncAvailableCurrencies(
                with: newCurrencies,
                preferredCurrency: environment.userProfile.baseCurrency
            )
        }
        .onChange(of: environment.accounts) { _, _ in
            viewModel.syncActiveAccounts(environment.activeAccounts)
        }
        .onChange(of: environment.userProfile.baseCurrency) { _, newBaseCurrency in
            viewModel.syncAvailableCurrencies(
                with: environment.activeCurrencies,
                preferredCurrency: newBaseCurrency
            )
        }
        .onChange(of: environment.appLanguage) { _, _ in
            refreshQuickAddCTA()
            refreshStreakCardMessage()
            triggerIgguMessageAnimation()
        }
        .onChange(of: viewModel.streakCount) { _, _ in
            refreshStreakCardMessage()
            triggerIgguMessageAnimation()
        }
        .onChange(of: viewModel.hasTransactionsToday) { _, _ in
            refreshStreakCardMessage()
        }
        .onChange(of: viewModel.todayEntriesCount) { _, _ in
            triggerIgguMessageAnimation()
        }
        .onChange(of: viewModel.rawInput) { _, _ in
            dismissCategoryDropdown()
            keepComposerOpenIfUserContinuedTyping()
            guard isParserDemoRunning, isApplyingParserDemoInput == false else { return }
            guard viewModel.rawInput != parserDemoExpectedInput else { return }
            cancelParserDemo(transferFocusToUser: true, clearsInput: false)
        }
        .onChange(of: environment.initialOnboardingStep) { _, newValue in
            startOnboardingCTAGlowIfNeeded()
            updateInterfaceIntroPulse()
            if newValue == .interfaceIntro {
                interfaceIntroAnimationTrigger += 1
                isInterfaceIntroTextFinished = false
                isInterfaceIntroSkipVisible = false
                hasInterfaceIntroInteractionStarted = false
                hasParserDemoRun = false
                resetComposerOnboardingFlow()
                cancelParserDemo(transferFocusToUser: false, clearsInput: true)
            }
            if newValue == nil {
                triggerIgguMessageAnimation()
                openQuickEntryComposerOnLaunchIfNeeded()
            }
        }
        .onChange(of: environment.router.selectedScreen) { _, _ in
            startOnboardingCTAGlowIfNeeded()
            updateInterfaceIntroPulse()
            if isHomeScreenActive == false {
                if isComposerPresented {
                    closeComposer()
                } else {
                    dismissComposerKeyboard()
                }
            }
            if isHomeScreenActive {
                showMainMenuIfNeeded()
            }
        }
    }

    private var mainContent: some View {
            GeometryReader { proxy in
                VStack(spacing: 0) {
                    Spacer(minLength: max(proxy.size.height * 0.04, 20))

                if isInterfaceIntroActive == false {
                    igguHeroTile(screenHeight: proxy.size.height)
                }

                if isInterfaceIntroActive {
                    interfaceIntroIgguBlock
                } else {
                    homeStatsRow

                    if environment.activeAccounts.isEmpty == false {
                        accountBalanceCards
                            .padding(.top, 10)
                    }
                }

                Spacer(minLength: max(proxy.size.height * 0.04, 18))

                quickInputLauncher(screenHeight: proxy.size.height)

                Spacer(minLength: 18)

                incomeExpenseRow(screenHeight: proxy.size.height)
                    .padding(.bottom, max(proxy.safeAreaInsets.bottom + 98, 110))
            }
            .padding(.horizontal, 22)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func igguHeroTile(screenHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text(environment.copy.igguLabel)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.orange.opacity(0.78))
                    .tracking(1.2)

                if isInitialOnboardingActive == false {
                    AnimatedIgguMessageText(
                        text: igguDailyMessage,
                        animationTrigger: igguMessageAnimationTrigger,
                        fontSize: igguMessageFontSize(screenHeight: screenHeight, text: igguDailyMessage),
                        isActive: isHomeScreenActive
                    )
                    .layoutPriority(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 38)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.white.opacity(0.70))
        )
        .overlay(
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(Color.white.opacity(0.72), lineWidth: 1)

                IguanaReplyMark()
                    .frame(width: 30, height: 30)
                    .padding(.trailing, 20)
                    .padding(.bottom, 18)
            }
        )
        .shadow(color: AppPalette.orange.opacity(0.10), radius: 22, x: 0, y: 12)
    }

    private var homeStatsRow: some View {
        EqualHeightHStackLayout(spacing: 12) {
            homeStatTile(
                title: environment.copy.streakCardTitle,
                value: "\(viewModel.streakCount)",
                subtitle: streakCardMessage.isEmpty
                    ? environment.copy.randomStreakCardMessage(streakCount: viewModel.streakCount, hasTodayEntry: viewModel.hasTransactionsToday)
                    : streakCardMessage,
                tint: streakCardTint,
                style: .streak
            )

            homeStatTile(
                title: environment.copy.activityTitle,
                value: "\(viewModel.todayEntriesCount)",
                subtitle: environment.copy.entriesToday(viewModel.todayEntriesCount, goal: viewModel.dailyEntryGoal),
                tint: activityCardTint,
                style: .default
            )
        }
        .padding(.top, 10)
    }

    private var interfaceIntroIgguBlock: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Text(environment.copy.igguLabel)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(AppPalette.orange.opacity(0.78))
                    .tracking(1.2)

                HomeInterfaceIntroTypewriterText(
                    segments: [
                        .init(text: environment.copy.onboardingInterfaceLine1, pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingInterfaceLine2)", pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingInterfaceLine3)", pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingInterfaceLine4)", pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingInterfaceLine5)", pauseAfterMilliseconds: 0)
                    ],
                    animationTrigger: interfaceIntroAnimationTrigger,
                    font: .system(size: 19, weight: .black, design: .rounded),
                    color: homeLauncherTextColor,
                    lineSpacing: 5,
                    onFinished: {
                        guard isInterfaceIntroActive else { return }
                        withAnimation(.easeOut(duration: 0.24)) {
                            isInterfaceIntroTextFinished = true
                        }
                        updateInterfaceIntroPulse()
                        Task {
                            try? await Task.sleep(for: .seconds(5))
                            guard Task.isCancelled == false else { return }
                            await MainActor.run {
                                guard isInterfaceIntroActive else { return }
                                withAnimation(.easeOut(duration: 0.24)) {
                                    isInterfaceIntroSkipVisible = true
                                }
                            }
                        }
                    }
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.70))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.72), lineWidth: 1)
            )
            .shadow(color: AppPalette.orange.opacity(0.10), radius: 22, x: 0, y: 12)

            Button {
                environment.completeInitialInterfaceIntro()
            } label: {
                Text(environment.copy.onboardingInterfaceSkip)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(homeLauncherPlaceholderColor.opacity(0.72))
            }
            .buttonStyle(.plain)
            .opacity(isInterfaceIntroSkipVisible ? 1 : 0)
            .allowsHitTesting(isInterfaceIntroSkipVisible)
        }
        .padding(.top, 10)
        .onAppear {
            interfaceIntroAnimationTrigger += 1
            isInterfaceIntroTextFinished = false
            isInterfaceIntroSkipVisible = false
            hasInterfaceIntroInteractionStarted = false
            updateInterfaceIntroPulse()
        }
    }

    private var composerOnboardingSkipButton: some View {
        Button(environment.copy.onboardingInterfaceSkip) {
            finishComposerOnboardingFromUserAction()
        }
        .font(.system(size: 13, weight: .black, design: .rounded))
        .foregroundStyle(AppPalette.orange)
        .padding(.horizontal, 18)
        .frame(height: 34)
        .background(
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.78))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(Color.white.opacity(0.72), lineWidth: 1)
        )
    }

    private var igguDailyMessage: String {
        viewModel.igguDailyMessage
    }

    private var streakCardTint: Color {
        viewModel.streakCount <= 2 ? AppPalette.teal : AppPalette.orange
    }

    private var activityCardTint: Color {
        viewModel.todayEntriesCount >= 5 ? AppPalette.orange : AppPalette.teal
    }

    private func homeStatTile(
        title: String,
        value: String,
        subtitle: String,
        tint: Color,
        style: HomeStatTileStyle
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(style.captionColor(tint: tint))
                    .tracking(0.8)

                if style == .streak {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.98),
                                    Color(red: 1.0, green: 0.94, blue: 0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color.white.opacity(0.45), radius: 6)
                }
            }

            Text(value)
                .font(.system(size: style.valueFontSize, weight: .black, design: .rounded))
                .foregroundStyle(style.valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .shadow(color: style.valueGlowColor.opacity(style == .streak ? 0.55 : 0), radius: style == .streak ? 16 : 0)
                .shadow(color: style.valueGlowColor.opacity(style == .streak ? 0.28 : 0), radius: style == .streak ? 6 : 0)

            Text(subtitle)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(style.subtitleColor(colorScheme: colorScheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(style.backgroundFill(tint: tint))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(style.borderColor, lineWidth: 1)
        )
        .shadow(color: style.shadowColor(tint: tint), radius: 14, x: 0, y: 8)
    }

    private var backgroundLayer: some View {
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

            Circle()
                .fill(AppPalette.backgroundBlueSpot.opacity(0.10))
                .frame(width: 320, height: 320)
                .blur(radius: 38)
                .offset(x: -150, y: -240)

            Circle()
                .fill(AppPalette.backgroundPurpleSpot.opacity(0.10))
                .frame(width: 340, height: 340)
                .blur(radius: 42)
                .offset(x: 160, y: 300)
        }
        .ignoresSafeArea()
    }

    private func quickInputLauncher(screenHeight: CGFloat) -> some View {
        Button {
            handleInterfaceIntroInteractionIfNeeded()
            viewModel.selectKindAndContinue(.expense)
            closeMainMenuAndOpenComposer(selectionMode: false)
        } label: {
            Group {
                if viewModel.rawInput.isEmpty {
                    if onboardingCTAActive {
                        onboardingPromptText(
                            environment.copy.initialHomeCTA,
                            fontSize: inputFontSize(for: screenHeight) - 2
                        )
                    } else {
                        shimmeringPromptText(
                            quickAddCTA.isEmpty
                                ? environment.copy.randomQuickAddCTA(totalEntries: viewModel.transactions.count, hasTodayEntry: viewModel.hasTransactionsToday)
                                : quickAddCTA,
                            fontSize: inputFontSize(for: screenHeight) - 2
                        )
                    }
                } else {
                    Text(viewModel.rawInput)
                        .font(.system(size: inputFontSize(for: screenHeight), weight: .bold, design: .rounded))
                        .foregroundStyle(homeLauncherTextColor)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 84)
            .multilineTextAlignment(.center)
            .shadow(color: onboardingCTAActive ? AppPalette.orange.opacity(0.18 + (0.10 * onboardingCTAAccentOpacity)) : .clear, radius: onboardingCTAActive ? 18 : 0)
            .shadow(color: onboardingCTAActive ? AppPalette.orange.opacity(0.08 + (0.06 * onboardingCTAAccentOpacity)) : .clear, radius: onboardingCTAActive ? 30 : 0)
        }
        .scaleEffect(isInterfaceIntroAttentionActive ? interfaceIntroPulseScale : 1)
        .buttonStyle(.plain)
    }

    private func onboardingPromptText(_ text: String, fontSize: CGFloat) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(homeLauncherPlaceholderColor.opacity(0.92))
                    .tracking(0.8)

                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                AppPalette.orange.opacity(0.66),
                                AppPalette.green.opacity(0.54)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .tracking(0.8)
                    .opacity(onboardingCTAAccentOpacity)
            }

            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            AppPalette.orange.opacity(0.22),
                            AppPalette.orange.opacity(0.72),
                            AppPalette.green.opacity(0.32)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 108, height: 5)
                .scaleEffect(x: onboardingCTAUnderlineScale, y: 1, anchor: .center)
                .shadow(color: AppPalette.orange.opacity(0.18), radius: 10, y: 2)
        }
    }

    private func shimmeringPromptText(_ text: String, fontSize: CGFloat) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(homeLauncherPlaceholderColor)
            .tracking(0.8)
            .overlay {
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.50, green: 0.78, blue: 0.58).opacity(0.0),
                                Color(red: 0.72, green: 0.90, blue: 0.76).opacity(0.18),
                                Color(red: 0.88, green: 0.98, blue: 0.90).opacity(0.32),
                                Color(red: 0.72, green: 0.90, blue: 0.76).opacity(0.18),
                                Color(red: 0.50, green: 0.78, blue: 0.58).opacity(0.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .tracking(0.8)
                    .mask(
                        Rectangle()
                            .fill(.white)
                            .frame(width: 140)
                            .blur(radius: 18)
                            .offset(x: promptShimmerOffset)
                    )
            }
            .task(id: "\(isHomeScreenActive)-\(isComposerPresented)") {
                guard isHomeScreenActive, isComposerPresented == false else {
                    promptShimmerOffset = -220
                    return
                }

                while !Task.isCancelled {
                    promptShimmerOffset = -220
                    withAnimation(.linear(duration: 3.8)) {
                        promptShimmerOffset = 220
                    }
                    try? await Task.sleep(for: .milliseconds(3_800))
                }
            }
    }

    private func incomeExpenseRow(screenHeight: CGFloat) -> some View {
        HStack(spacing: 14) {
            transactionActionButton(
                title: environment.copy.income,
                systemImage: "arrow.down.left",
                tint: AppPalette.green,
                kind: .income,
                screenHeight: screenHeight
            )

            transactionActionButton(
                title: environment.copy.expense,
                systemImage: "arrow.up.right",
                tint: AppPalette.red,
                kind: .expense,
                screenHeight: screenHeight
            )
        }
    }

    private func transactionActionButton(
        title: String,
        systemImage: String,
        tint: Color,
        kind: QuickTransactionKind,
        screenHeight: CGFloat
    ) -> some View {
        Button {
            handleInterfaceIntroInteractionIfNeeded()
            viewModel.selectKindAndContinue(kind)
            closeMainMenuAndOpenComposer(selectionMode: true)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.bold))

                Text(title)
                    .font(.title2.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: actionButtonHeight(for: screenHeight))
            .background(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(tint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .stroke(Color.white.opacity(0.72), lineWidth: 1)
            )
            .shadow(color: tint.opacity(0.10), radius: 22, y: 12)
        }
        .scaleEffect(isInterfaceIntroAttentionActive ? interfaceIntroPulseScale : 1)
        .buttonStyle(.plain)
    }

    private func inputFontSize(for height: CGFloat) -> CGFloat {
        min(max(height * 0.043, 28), 34)
    }

    private func actionButtonHeight(for height: CGFloat) -> CGFloat {
        min(max(height * 0.16, 128), 164)
    }

    private var composerPanel: some View {
        VStack(alignment: .leading, spacing: composerPanelSpacing) {
            if isValidationBannerVisible, let validationBannerText {
                validationBanner(text: validationBannerText)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            if isComposerOnboardingTryStep {
                composerOnboardingSkipButton
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            composerHeaderRow

            composerInputRow

            composerParserPreviewSlot

            composerCategorySection

            if let suggestedCategoryDraft = viewModel.suggestedCategoryDraft {
                suggestedCategoryBanner(for: suggestedCategoryDraft)
            }

            HStack(spacing: 10) {
                composerKindButton(
                    title: environment.copy.income,
                    kind: .income,
                    tint: AppPalette.green
                )

                composerKindButton(
                    title: environment.copy.expense,
                    kind: .expense,
                    tint: AppPalette.red
                )
            }

            previewActionSlot
        }
        .padding(composerPanelPadding)
        .background(
            ZStack {
                Ellipse()
                    .fill(Color.white.opacity(0.42))
                    .frame(height: 290)
                    .blur(radius: 34)

                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [
                                AppPalette.teal.opacity(0.10),
                                AppPalette.redEnd.opacity(0.08)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 250)
                    .blur(radius: 42)
            }
            .allowsHitTesting(false)
        )
    }

    private var composerStatsRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            composerStatText(
                title: environment.copy.streakCardTitle,
                value: viewModel.streakCount,
                tint: AppPalette.orange
            )

            Spacer(minLength: 16)

            composerStatText(
                title: environment.copy.activityTitle,
                value: viewModel.todayEntriesCount,
                tint: AppPalette.teal
            )
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .lineLimit(1)
        .minimumScaleFactor(0.72)
    }

    private func composerStatText(title: String, value: Int, tint: Color) -> some View {
        (Text(title + " ")
            .foregroundStyle(Color.primary.opacity(0.62))
         + Text("\(value)")
            .foregroundStyle(tint))
        .font(.system(size: 17, weight: .black, design: .rounded))
    }

    private var composerAccountMenu: some View {
        Menu {
            ForEach(environment.activeAccounts) { account in
                Button(environment.copy.localizedAccountName(account)) {
                    viewModel.selectAccount(account)
                }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 11, weight: .black))

                Text(selectedComposerAccountName)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .black))
            }
            .foregroundStyle(composerPrimaryTextColor)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.76))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var selectedComposerAccountName: String {
        if let account = environment.activeAccounts.first(where: { $0.id == viewModel.selectedAccountID })
            ?? environment.activeAccounts.first {
            return environment.copy.localizedAccountName(account)
        }

        return environment.copy.localizedAccountName(Account.systemAccounts[0])
    }

    private var accountBalanceCards: some View {
        let pages = accountBalancePages

        return Group {
            if pages.count <= 1 {
                accountBalanceCardsRow(accounts: pages.first ?? [])
            } else {
                VStack(spacing: 7) {
                    TabView(selection: $accountBalancePage) {
                        ForEach(pages.indices, id: \.self) { pageIndex in
                            accountBalanceCardsRow(accounts: pages[pageIndex])
                                .tag(pageIndex)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: 58)

                    HStack(spacing: 6) {
                        ForEach(pages.indices, id: \.self) { pageIndex in
                            Circle()
                                .fill(pageIndex == accountBalancePage ? AppPalette.teal : Color.primary.opacity(0.18))
                                .frame(width: 6, height: 6)
                        }
                    }
                }
                .onChange(of: pages.count) { _, pageCount in
                    guard accountBalancePage >= pageCount else { return }
                    accountBalancePage = max(pageCount - 1, 0)
                }
            }
        }
    }

    private var accountBalancePages: [[Account]] {
        let accounts = environment.activeAccounts
        guard accounts.count > 3 else { return [accounts] }
        return [
            Array(accounts.prefix(3)),
            Array(accounts.dropFirst(3))
        ].filter { $0.isEmpty == false }
    }

    private func accountBalanceCardsRow(accounts: [Account]) -> some View {
        HStack(spacing: 8) {
            ForEach(accounts) { account in
                accountBalanceCard(account, isCentered: accounts.count < 3)
            }
        }
    }

    private func accountBalanceCard(_ account: Account, isCentered: Bool) -> some View {
        VStack(alignment: isCentered ? .center : .leading, spacing: 3) {
            Text(environment.copy.localizedAccountName(account))
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color.black.opacity(0.54))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .multilineTextAlignment(isCentered ? .center : .leading)

            Text(accountBalanceText(for: account))
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(accountBalanceMinorUnits(for: account) >= 0 ? AppPalette.green : AppPalette.red)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .multilineTextAlignment(isCentered ? .center : .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.68))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.68), lineWidth: 1)
        )
    }

    private func accountBalanceText(for account: Account) -> String {
        let amount = accountBalanceMinorUnits(for: account)
        let formatted = CurrencyFormatter.string(
            for: abs(amount),
            currencyCode: environment.userProfile.baseCurrency
        )
        return amount < 0 ? "-\(formatted)" : formatted
    }

    private func accountBalanceMinorUnits(for account: Account) -> Int {
        viewModel.transactions
            .filter { $0.accountID == account.id }
            .reduce(0) { result, transaction in
                let amount = environment.convertedMinorUnits(
                    transaction.amountMinorUnits,
                    from: transaction.currencyCode,
                    to: environment.userProfile.baseCurrency
                )
                return result + (transaction.type == .income ? amount : -amount)
            }
    }

    private func composerTopControlsPadding(proxySafeAreaTop: CGFloat) -> CGFloat {
        max(max(proxySafeAreaTop, windowSafeAreaTop) + 2, 56)
    }

    private var windowSafeAreaTop: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .safeAreaInsets.top ?? 0
    }

    private var composerHeaderRow: some View {
        HStack {
            if isComposerPrimaryExperience == false {
                Button {
                    closeComposer()
                } label: {
                    Text(environment.copy.cancel)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(composerSecondaryTextColor)
                }
                .buttonStyle(.plain)
            } else {
                Color.clear
                    .frame(width: 1, height: 20)
            }

            Spacer(minLength: 0)

            Button {
                openTransactionDateEditor()
            } label: {
                VStack(alignment: .trailing, spacing: 2) {
                    if viewModel.hasCustomTransactionDate {
                        Text(selectedTransactionDateText)
                            .font(.caption.weight(.black))
                            .foregroundStyle(Color.blue)
                            .lineLimit(1)
                    }

                    Text(environment.copy.changeTime)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(composerSecondaryTextColor)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var composerInputRow: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .leading) {
                if viewModel.rawInput.isEmpty {
                    AnimatedComposerPlaceholder(
                        isActive: isHomeScreenActive && isComposerPresented && isInterfaceIntroActive == false,
                        phrases: environment.copy.composerPlaceholderExamples
                    )
                }

                TextField("", text: limitedRawInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.default)
                    .font(.system(size: composerInputFontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(composerPrimaryTextColor)
                    .focused($isQuickInputFocused)
                    .submitLabel(.done)
                    .onTapGesture {
                        dismissCategoryDropdown()
                        cancelParserDemo(transferFocusToUser: true, clearsInput: true)
                    }
                    .onSubmit {
                        handleKeyboardSubmit()
                    }
            }

            Menu {
                ForEach(viewModel.availableCurrencies, id: \.self) { currency in
                    Button(currency) {
                        viewModel.setCurrency(currency)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(viewModel.selectedCurrency)
                        .font(composerCurrencyFont)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(composerPrimaryTextColor)
                .padding(.horizontal, isOnboardingComposerCompact ? 10 : 12)
                .padding(.vertical, isOnboardingComposerCompact ? 8 : 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.72))
                )
            }
        }
        .padding(.horizontal, isOnboardingComposerCompact ? 14 : 18)
        .padding(.vertical, isOnboardingComposerCompact ? 8 : 12)
        .overlay(alignment: .bottom) {
            Capsule(style: .continuous)
                .fill(composerDividerColor)
                .frame(height: 2)
                .padding(.horizontal, 2)
        }
    }

    private var limitedRawInput: Binding<String> {
        Binding(
            get: { viewModel.rawInput },
            set: { newValue in
                viewModel.rawInput = String(newValue.prefix(Transaction.maxRawInputLength))
            }
        )
    }

    private var parserDemoHint: some View {
        HomeInterfaceIntroTypewriterText(
            segments: [
                .init(text: environment.copy.onboardingParserHint, pauseAfterMilliseconds: 0)
            ],
            animationTrigger: parserDemoHintTrigger,
            font: .system(size: 16, weight: .black, design: .rounded),
            color: composerPrimaryTextColor,
            lineSpacing: 3,
            onFinished: {
                scheduleParserDemoAfterHint()
            }
        )
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.78))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppPalette.orange.opacity(0.24), lineWidth: 1)
        )
        .shadow(color: AppPalette.orange.opacity(0.10), radius: 14, y: 6)
    }

    private func suggestedCategoryBanner(for draft: SuggestedCategoryDraft) -> some View {
        Button {
            viewModel.addSuggestedCategory()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color(hex: draft.colorHex))

                VStack(alignment: .leading, spacing: 2) {
                    Text(environment.copy.addCategory)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(composerSecondaryTextColor)

                    HStack(spacing: 6) {
                        Image(systemName: draft.icon)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: draft.colorHex))

                        Text(environment.copy.localizedCategoryName(draft.name))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(composerPrimaryTextColor)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.68))
            )
        }
        .buttonStyle(.plain)
    }

    private func composerCategoryButton(for category: Category) -> some View {
        let isSelected = viewModel.selectedCategoryID == category.id
        let categoryColor = Color(hex: category.colorHex)

        return Button {
            viewModel.selectCategory(category)
        } label: {
            VStack(spacing: isOnboardingComposerCompact ? 4 : 6) {
                Image(systemName: category.icon)
                    .font(isOnboardingComposerCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))

                Text(environment.copy.localizedCategoryName(category.name))
                    .font(isOnboardingComposerCompact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .frame(width: composerCategoryTileWidth, height: composerCategoryTileHeight)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(categoryColor.opacity(isSelected ? 0.98 : 0.78))
                    .shadow(
                        color: categoryColor.opacity(isSelected ? 0.24 : 0.12),
                        radius: isSelected ? 14 : 8,
                        x: 0,
                        y: 6
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(isSelected ? 0.78 : 0.32), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var composerCategorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: composerCategoryTileSpacing) {
                ForEach(viewModel.quickCategoriesForSelectedKind) { category in
                    composerCategoryButton(for: category)
                }

                composerOverflowCategoriesButton
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .overlay(alignment: .bottomTrailing) {
            if viewModel.isRecentCategoriesExpanded {
                composerOverflowCategoriesPanel
                    .frame(width: composerOverflowPanelWidth)
                    .offset(x: -(composerCategoryTileWidth + composerCategoryTileSpacing), y: -4)
                    .transition(.scale(scale: 0.96, anchor: .bottomTrailing).combined(with: .opacity))
                    .zIndex(4)
            }
        }
        .zIndex(4)
    }

    private var composerOverflowCategoriesButton: some View {
        Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
                viewModel.isRecentCategoriesExpanded.toggle()
            }
        } label: {
            VStack(spacing: isOnboardingComposerCompact ? 4 : 6) {
                Image(systemName: "square.grid.2x2")
                    .font(isOnboardingComposerCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))

                Text(environment.copy.more)
                    .font(isOnboardingComposerCompact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(composerPrimaryTextColor)
            .frame(width: composerCategoryTileWidth, height: composerCategoryTileHeight)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.68))
            )
        }
        .buttonStyle(.plain)
    }

    private var composerOverflowCategoriesPanel: some View {
        VStack(spacing: 10) {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 8) {
                    ForEach(composerDropdownCategories) { category in
                        composerOverflowCategoryRow(for: category)
                    }

                    composerAddCategoryRow
                }
                .padding(10)
            }
            .scrollIndicators(.visible)
            .frame(height: composerOverflowPanelHeight)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.96))
                .shadow(color: Color.black.opacity(0.14), radius: 24, x: 0, y: 14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.86), lineWidth: 1)
        )
    }

    private var composerDropdownCategories: [Category] {
        viewModel.overflowCategoriesForSelectedKind
    }

    private func composerOverflowCategoryRow(for category: Category) -> some View {
        let categoryColor = Color(hex: category.colorHex)

        return Button {
            viewModel.selectCategory(category)
            dismissCategoryDropdown()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: category.icon)
                    .font(.headline.weight(.bold))
                    .frame(width: 24, height: 24)

                Text(environment.copy.localizedCategoryName(category.name))
                    .font(isOnboardingComposerCompact ? .caption.weight(.bold) : .subheadline.weight(.bold))
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: composerOverflowRowHeight)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(categoryColor.opacity(0.86))
            )
        }
        .buttonStyle(.plain)
    }

    private var composerAddCategoryRow: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
                    viewModel.isRecentCategoriesExpanded = false
                    isAddingCategoryFromDropdown = true
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    isNewCategoryNameFocused = true
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle.fill")
                        .font(.headline.weight(.bold))

                    Text(environment.copy.addCategory.uppercased())
                        .font(.caption.weight(.black))
                        .lineLimit(1)

                    Spacer(minLength: 0)
                }
                .foregroundStyle(AppPalette.teal)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .frame(height: composerOverflowRowHeight)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(AppPalette.teal.opacity(0.12))
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var categoryCreationOverlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(environment.copy.addCategory)
                    .font(.headline.weight(.black))
                    .foregroundStyle(composerPrimaryTextColor)

                Spacer(minLength: 0)

                Button {
                    cancelNewCategoryFromDropdown()
                } label: {
                    Text(environment.copy.cancel)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(composerSecondaryTextColor)
                }
                .buttonStyle(.plain)
            }

            TextField(environment.copy.categoryTitle, text: $newCategoryName)
                .textInputAutocapitalization(.words)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color(hex: newCategoryColorHex))
                .tint(Color(hex: newCategoryColorHex))
                .focused($isNewCategoryNameFocused)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(0.05))
                )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(homeCategoryIcons.prefix(12), id: \.self) { icon in
                        Button {
                            newCategoryIcon = icon
                        } label: {
                            Image(systemName: icon)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(
                                    newCategoryIcon == icon ? .white : Color(hex: newCategoryColorHex)
                                )
                                .frame(width: 36, height: 36)
                                .background(
                                    Circle()
                                        .fill(
                                            newCategoryIcon == icon
                                                ? Color(hex: newCategoryColorHex)
                                                : Color.black.opacity(0.05)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 7) {
                ForEach(categoryCreationPresetColors, id: \.self) { colorHex in
                    Button {
                        newCategoryColorHex = colorHex
                        newCategoryCustomColor = Color(hex: colorHex)
                    } label: {
                        Circle()
                            .fill(Color(hex: colorHex))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: newCategoryColorHex == colorHex ? 3 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }

                ColorPicker("", selection: newCategoryCustomColorBinding, supportsOpacity: false)
                    .labelsHidden()
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(Color.black.opacity(0.05))
                    )
                    .overlay(
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .allowsHitTesting(false)
                    )
            }

            Button {
                saveNewCategoryFromDropdown()
            } label: {
                Text(environment.copy.saveCategory)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color(hex: newCategoryColorHex))
                    )
            }
            .buttonStyle(.plain)
            .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
        }
        .padding(14)
        .frame(maxWidth: 340)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.96))
                .shadow(color: Color.black.opacity(0.18), radius: 28, x: 0, y: 16)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.86), lineWidth: 1)
        )
    }

    private func saveNewCategoryFromDropdown() {
        viewModel.addAndSelectCategory(
            name: newCategoryName,
            icon: newCategoryIcon,
            colorHex: newCategoryColorHex
        )
        newCategoryName = ""
        newCategoryIcon = "square.grid.2x2.fill"
        newCategoryColorHex = "#2A9D8F"
        newCategoryCustomColor = Color(hex: "#2A9D8F")
        isAddingCategoryFromDropdown = false
        isNewCategoryNameFocused = false
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            viewModel.isRecentCategoriesExpanded = false
        }
    }

    private func cancelNewCategoryFromDropdown() {
        newCategoryName = ""
        newCategoryIcon = "square.grid.2x2.fill"
        newCategoryColorHex = "#2A9D8F"
        newCategoryCustomColor = Color(hex: "#2A9D8F")
        isNewCategoryNameFocused = false
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isAddingCategoryFromDropdown = false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            guard isComposerPresented else { return }
            isQuickInputFocused = true
        }
    }

    private func dismissCategoryDropdown() {
        guard viewModel.isRecentCategoriesExpanded else { return }

        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            viewModel.isRecentCategoriesExpanded = false
        }
    }

    private func openCategoryDropdown() {
        cancelParserDemo(transferFocusToUser: true, clearsInput: false)

        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            viewModel.isRecentCategoriesExpanded = true
        }
    }

    private var transactionDateEditorOverlay: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(environment.copy.changeTime)
                    .font(.headline.weight(.black))
                    .foregroundStyle(composerPrimaryTextColor)

                Spacer(minLength: 0)

                Button {
                    cancelTransactionDateEditor()
                } label: {
                    Text(environment.copy.cancel)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(composerSecondaryTextColor)
                }
                .buttonStyle(.plain)
            }

            DatePicker(
                environment.copy.changeTime,
                selection: $transactionDateDraft,
                in: ...Date(),
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .foregroundStyle(Color.black.opacity(0.84))
            .environment(\.colorScheme, .light)
            .frame(maxWidth: .infinity, alignment: .leading)

            if viewModel.hasCustomTransactionDate {
                Button {
                    resetTransactionDateEditor()
                } label: {
                    Text(environment.copy.cancelTimeChanges)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(AppPalette.red)
                        )
                }
                .buttonStyle(.plain)
            }

            Button {
                saveTransactionDateEditor()
            } label: {
                Text(environment.copy.save)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AppPalette.teal)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: 340)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.96))
                .shadow(color: Color.black.opacity(0.18), radius: 28, x: 0, y: 16)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.86), lineWidth: 1)
        )
    }

    private func openTransactionDateEditor() {
        transactionDateDraft = min(viewModel.selectedTransactionDate, Date())
        isNewCategoryNameFocused = false
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            viewModel.isRecentCategoriesExpanded = false
            isAddingCategoryFromDropdown = false
            isTransactionDateEditorPresented = true
        }
    }

    private func saveTransactionDateEditor() {
        viewModel.setTransactionDate(min(transactionDateDraft, Date()))
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isTransactionDateEditorPresented = false
        }
        restoreComposerInputFocus()
    }

    private func cancelTransactionDateEditor() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isTransactionDateEditorPresented = false
        }
        restoreComposerInputFocus()
    }

    private func resetTransactionDateEditor() {
        viewModel.resetTransactionDate()
        transactionDateDraft = viewModel.selectedTransactionDate
        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isTransactionDateEditorPresented = false
        }
        restoreComposerInputFocus()
    }

    private func restoreComposerInputFocus() {
        focusComposerInputWithRetries()
        scheduleComposerRevealFallback()
    }

    private func composerKindButton(title: String, kind: QuickTransactionKind, tint: Color) -> some View {
        let isSelected = viewModel.selectedKind == kind

        return Button {
            viewModel.selectKindAndContinue(kind)
        } label: {
            HStack {
                Text(title)
                    .font(isOnboardingComposerCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(isOnboardingComposerCompact ? .body.weight(.bold) : .title3.weight(.bold))
            }
            .foregroundStyle(isSelected ? .white : tint)
            .padding(.horizontal, isOnboardingComposerCompact ? 14 : 16)
            .padding(.vertical, isOnboardingComposerCompact ? 10 : 14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? tint : Color.white.opacity(0.68))
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var composerParserPreviewSlot: some View {
        if let parserPreview = viewModel.parserPreview {
            liveParserLine(for: parserPreview)
                .frame(maxWidth: .infinity)
                .frame(height: isOnboardingComposerCompact ? 28 : 34)
                .transition(.opacity)
        }
    }

    private func liveParserLine(for preview: HomeParserPreview) -> some View {
        let categoryTitle = environment.copy.localizedCategoryName(
            preview.categoryTitle == "General" ? environment.copy.generalCategory : preview.categoryTitle
        )
        let kindColor = viewModel.selectedKind == .income
            ? AppPalette.green
            : AppPalette.red
        let categoryColor = viewModel.selectedCategory.map { Color(hex: $0.colorHex) } ?? AppPalette.teal

        return VStack(spacing: 4) {
            (
                Text(environment.copy.transactionKind(viewModel.selectedKind))
                    .foregroundStyle(kindColor)
                + Text(" - ")
                    .foregroundStyle(composerSecondaryTextColor)
                + Text(categoryTitle)
                    .foregroundStyle(categoryColor)
                + Text(" - ")
                    .foregroundStyle(composerSecondaryTextColor)
                + Text("\(preview.amountText) \(preview.currencyCode)")
                    .foregroundStyle(composerPrimaryTextColor)
            )
            .font(isOnboardingComposerCompact ? .caption.weight(.bold) : .subheadline.weight(.bold))

            if preview.noteText.isEmpty == false {
                Text(preview.noteText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(composerSecondaryTextColor)
                    .lineLimit(2)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var previewActionSlot: some View {
        Group {
            if shouldShowComposerOnboardingCard {
                composerOnboardingCard
            } else if isComposerInputActive {
                previewActionRow
            } else if let latestTransaction = viewModel.latestTransactions.first {
                latestTransactionActionCard(latestTransaction)
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: shouldShowComposerOnboardingCard ? 104 : (isOnboardingComposerCompact ? 46 : 54))
    }

    private var shouldShowComposerOnboardingCard: Bool {
        isComposerOnboardingVisible
            && (composerOnboardingStage != .tryIt || isComposerInputActive == false)
    }

    private var composerOnboardingCard: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                IguanaReplyMark()
                    .frame(width: 30, height: 30)

                HomeInterfaceIntroTypewriterText(
                    segments: [
                        .init(text: composerOnboardingText, pauseAfterMilliseconds: 0)
                    ],
                    animationTrigger: composerOnboardingTextTrigger,
                    font: .system(size: 13, weight: .black, design: .rounded),
                    color: composerPrimaryTextColor,
                    lineSpacing: 3,
                    onFinished: {
                        handleComposerOnboardingTextFinished()
                    }
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if isComposerOnboardingOKVisible {
                Button(environment.copy.initialOnboardingOkay) {
                    advanceComposerOnboardingFromOK()
                }
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .frame(height: 34)
                .background(Capsule(style: .continuous).fill(AppPalette.orangeGradient))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 104)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.78))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.74), lineWidth: 1)
        )
    }

    private var previewActionRow: some View {
        Button {
            if let savedTransaction = viewModel.confirmPreview() {
                if isComposerOnboardingTryStep {
                    showComposerOnboardingSuccess()
                } else {
                    showSavedTransactionToast(for: savedTransaction, closesComposerOnDismiss: true)
                    completeInterfaceIntroIfNeeded()
                }
            } else {
                showValidationFeedback()
            }
        } label: {
            Text(composerConfirmTitle)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: isOnboardingComposerCompact ? 46 : 54)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(viewModel.selectedKind == .income ? AppPalette.green : AppPalette.red)
                )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.canSave == false)
        .opacity(viewModel.canSave ? 1 : 0.5)
    }

    private var composerConfirmTitle: String {
        let titles = environment.copy.composerConfirmButtonTitles
        guard titles.isEmpty == false else { return environment.copy.previewConfirm }
        return titles[composerConfirmTitleIndex % titles.count]
    }

    private func latestTransactionActionCard(_ transaction: Transaction) -> some View {
        let categoryColor = Color(hex: transaction.category.colorHex)
        let amountColor = transaction.type == .income ? AppPalette.green : AppPalette.red

        return Button {
            environment.router.open(.history)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: transaction.category.icon)
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(categoryColor))

                VStack(alignment: .leading, spacing: 2) {
                    Text(environment.copy.localizedCategoryName(transaction.category.name))
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(composerPrimaryTextColor)
                        .lineLimit(1)

                    if transaction.note.isEmpty == false {
                        Text(transaction.note)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(composerSecondaryTextColor)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Text(latestTransactionAmountText(transaction))
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(amountColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: isOnboardingComposerCompact ? 46 : 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var isComposerInputActive: Bool {
        viewModel.rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    private func latestTransactionAmountText(_ transaction: Transaction) -> String {
        let formattedAmount = CurrencyFormatter.string(
            for: transaction.amountMinorUnits,
            currencyCode: transaction.currencyCode
        )
        return transaction.type == .income ? "+\(formattedAmount)" : "-\(formattedAmount)"
    }

    private func composerBottomPadding(safeAreaBottom: CGFloat) -> CGFloat {
        let keyboardLift = max(keyboardHeight - safeAreaBottom, 0)
        return keyboardLift + (isOnboardingComposerCompact ? 2 : 12)
    }

    private func categoryCreationBottomPadding(safeAreaBottom: CGFloat) -> CGFloat {
        let keyboardLift = max(keyboardHeight - safeAreaBottom, 0)
        return keyboardLift + 22
    }

    private func keyboardAnimation(from notification: Notification) -> Animation {
        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
        return .easeOut(duration: duration ?? 0.22)
    }

    private func handleKeyboardSubmit() {
        cancelParserDemo(transferFocusToUser: true, clearsInput: false)
        if viewModel.canSave {
            if let savedTransaction = viewModel.confirmPreview() {
                if isComposerOnboardingTryStep {
                    showComposerOnboardingSuccess()
                } else {
                    showSavedTransactionToast(for: savedTransaction, closesComposerOnDismiss: true)
                    completeInterfaceIntroIfNeeded()
                }
                restoreComposerInputFocus()
                return
            }
        }

        showValidationFeedback()
    }

    private func showSavedTransactionToast(for transaction: Transaction, closesComposerOnDismiss: Bool = false) {
        let categoryTitle = environment.copy.localizedCategoryName(transaction.category.name)
        let amountText = savedTransactionToastAmountText(for: transaction)
        closesComposerAfterSavedToast = closesComposerOnDismiss
        closeComposerAfterToastWorkItem?.cancel()
        closeComposerAfterToastWorkItem = nil
        savedTransactionToastText = environment.copy.igguSavedTransactionToast(
            amount: amountText,
            category: categoryTitle
        )
        savedTransactionToastTrigger += 1
    }

    private func hideSavedTransactionToast() {
        let shouldCloseComposer = closesComposerAfterSavedToast
        closesComposerAfterSavedToast = false
        withAnimation(.easeOut(duration: 0.14)) {
            savedTransactionToastText = nil
        }

        if shouldCloseComposer {
            let workItem = DispatchWorkItem {
                guard viewModel.rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                closeComposer()
            }
            closeComposerAfterToastWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: workItem)
        }
    }

    private func keepComposerOpenIfUserContinuedTyping() {
        guard savedTransactionToastText != nil || closeComposerAfterToastWorkItem != nil else { return }
        guard viewModel.rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return }

        closesComposerAfterSavedToast = false
        closeComposerAfterToastWorkItem?.cancel()
        closeComposerAfterToastWorkItem = nil
    }

    private func savedTransactionToastAmountText(for transaction: Transaction) -> String {
        let number = NSDecimalNumber(decimal: transaction.amount)
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: environment.appLanguage.localeIdentifier)
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2

        let amount = formatter.string(from: number) ?? "\(transaction.amount)"
        return "\(amount) \(transaction.currencyCode)"
    }

    private func openComposer(selectionMode: Bool) {
        focusComposerWorkItem?.cancel()
        revealComposerWorkItem?.cancel()
        randomizeComposerConfirmTitle()
        isMainMenuPresented = false
        environment.setHomeMainMenuPresented(false)
        refreshQuickAddCTA()
        usesSelectionMode = selectionMode
        isQuickInputFocused = false
        isComposerVisible = false
        composerEntranceOffset = -18
        withAnimation(.spring(response: 0.2, dampingFraction: 0.92)) {
            isComposerPresented = true
        }

        startParserDemoIfNeeded()
        startComposerOnboardingFlowIfNeeded()

        if selectionMode, viewModel.isQuickGestureTutorialActive {
            if isInterfaceIntroActive == false {
                showComposerBanner(text: environment.copy.quickGestureDiscoveryHint, style: .tutorial)
            }
        }

        let focusWorkItem = DispatchWorkItem {
            focusComposerInputWithRetries()
        }
        focusComposerWorkItem = focusWorkItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: focusWorkItem)

        scheduleComposerRevealFallback()
    }

    private func randomizeComposerConfirmTitle() {
        let titleCount = environment.copy.composerConfirmButtonTitles.count
        guard titleCount > 0 else { return }
        composerConfirmTitleIndex = Int.random(in: 0..<titleCount)
    }

    private func openMainMenu() {
        dismissCategoryDropdown()
        pauseComposerAnimationWork()
        isQuickInputFocused = false
        isNewCategoryNameFocused = false
        usesSelectionMode = false
        triggerIgguMessageAnimation()

        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isComposerVisible = false
            isMainMenuPresented = true
        }
        environment.setHomeMainMenuPresented(true)
    }

    private func closeMainMenuAndOpenComposer(selectionMode: Bool) {
        withAnimation(.easeOut(duration: 0.14)) {
            isMainMenuPresented = false
        }
        environment.setHomeMainMenuPresented(false)
        openComposer(selectionMode: selectionMode)
    }

    private func closeComposer() {
        guard isComposerPrimaryExperience == false else {
            restoreComposerFocus()
            return
        }

        let shouldCompleteInterfaceIntroOnClose = isInterfaceIntroActive
            && (isComposerOnboardingTryStep || composerOnboardingStage == .success)
        cancelParserDemo(transferFocusToUser: false, clearsInput: true)
        composerOnboardingTask?.cancel()
        focusComposerWorkItem?.cancel()
        revealComposerWorkItem?.cancel()
        closeComposerAfterToastWorkItem?.cancel()
        focusComposerWorkItem = nil
        revealComposerWorkItem = nil
        closeComposerAfterToastWorkItem = nil
        viewModel.dismissComposer()
        isQuickInputFocused = false
        isNewCategoryNameFocused = false
        withAnimation(.spring(response: 0.2, dampingFraction: 0.92)) {
            isComposerVisible = false
            isComposerPresented = false
        }
        usesSelectionMode = false
        isAddingCategoryFromDropdown = false
        isTransactionDateEditorPresented = false
        isValidationBannerVisible = false
        validationBannerText = nil

        if shouldCompleteInterfaceIntroOnClose {
            completeInterfaceIntroIfNeeded()
            resetComposerOnboardingFlow()
        }

        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
            isMainMenuPresented = true
        }
        environment.setHomeMainMenuPresented(true)
    }

    private func startParserDemoIfNeeded() {
        // The composer onboarding now runs a staged demo after the user opens the composer.
    }

    private func startComposerOnboardingFlowIfNeeded() {
        guard isInterfaceIntroActive else { return }
        guard isComposerOnboardingActive == false else { return }

        composerOnboardingTask?.cancel()
        composerOnboardingStage = .first
        isComposerOnboardingActive = true
        isComposerOnboardingTextFinished = false
        isComposerOnboardingOKVisible = false
        composerOnboardingTextTrigger += 1
        viewModel.rawInput = ""
        viewModel.selectKindAndContinue(.expense)
    }

    private func resetComposerOnboardingFlow() {
        composerOnboardingTask?.cancel()
        composerOnboardingTask = nil
        composerOnboardingStage = .first
        isComposerOnboardingActive = false
        isComposerOnboardingTextFinished = false
        isComposerOnboardingOKVisible = false
    }

    private func handleComposerOnboardingTextFinished() {
        guard isComposerOnboardingActive, isInterfaceIntroActive else { return }
        isComposerOnboardingTextFinished = true

        switch composerOnboardingStage {
        case .first:
            withAnimation(.easeOut(duration: 0.18)) {
                isComposerOnboardingOKVisible = true
            }
        case .second:
            runComposerOnboardingSecondDemo()
        case .third:
            runComposerOnboardingThirdDemo()
        case .tryIt:
            break
        case .success:
            composerOnboardingTask?.cancel()
            composerOnboardingTask = Task {
                try? await Task.sleep(for: .milliseconds(1_500))
                guard Task.isCancelled == false else { return }
                await MainActor.run {
                    closeComposer()
                }
            }
        }
    }

    private func advanceComposerOnboardingFromOK() {
        guard isComposerOnboardingActive else { return }

        switch composerOnboardingStage {
        case .first:
            advanceComposerOnboarding(to: .second)
        case .second:
            advanceComposerOnboarding(to: .third)
        case .third:
            advanceComposerOnboarding(to: .tryIt)
        case .tryIt, .success:
            break
        }
    }

    private func advanceComposerOnboarding(to stage: ComposerOnboardingStage) {
        composerOnboardingTask?.cancel()
        composerOnboardingStage = stage
        isComposerOnboardingTextFinished = false
        withAnimation(.easeOut(duration: 0.12)) {
            isComposerOnboardingOKVisible = false
        }
        composerOnboardingTextTrigger += 1

        if stage == .second || stage == .third {
            viewModel.rawInput = ""
            viewModel.selectKindAndContinue(.expense)
        }

        if stage == .tryIt {
            viewModel.rawInput = ""
            viewModel.selectKindAndContinue(.expense)
            restoreComposerInputFocus()
        }
    }

    private func finishComposerOnboardingFromUserAction() {
        guard isComposerOnboardingTryStep else { return }
        closeComposer()
    }

    private func showComposerOnboardingSuccess() {
        composerOnboardingTask?.cancel()
        composerOnboardingStage = .success
        isComposerOnboardingActive = true
        isComposerOnboardingTextFinished = false
        isComposerOnboardingOKVisible = false
        composerOnboardingTextTrigger += 1
        isQuickInputFocused = true
    }

    private func runComposerOnboardingSecondDemo() {
        composerOnboardingTask?.cancel()
        composerOnboardingTask = Task {
            try? await Task.sleep(for: .milliseconds(1_500))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                isParserDemoRunning = true
                isQuickInputFocused = true
            }
            await runParserDemoEntry(text: environment.copy.onboardingComposerAmountDemoInput)
            guard Task.isCancelled == false else { return }
            try? await Task.sleep(for: .seconds(1))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                isParserDemoRunning = false
                withAnimation(.easeOut(duration: 0.18)) {
                    isComposerOnboardingOKVisible = true
                }
            }
        }
    }

    private func runComposerOnboardingThirdDemo() {
        composerOnboardingTask?.cancel()
        composerOnboardingTask = Task {
            try? await Task.sleep(for: .milliseconds(1_500))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                isParserDemoRunning = true
                isQuickInputFocused = true
                viewModel.selectKindAndContinue(.expense)
            }

            for input in environment.copy.onboardingComposerCategoryDemoInputs {
                await runParserDemoEntry(text: input)
                guard Task.isCancelled == false else { return }
                try? await Task.sleep(for: .milliseconds(650))
                await clearParserDemoInput()
                guard Task.isCancelled == false else { return }
            }

            try? await Task.sleep(for: .seconds(1))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                isParserDemoRunning = false
                withAnimation(.easeOut(duration: 0.18)) {
                    isComposerOnboardingOKVisible = true
                }
            }
        }
    }

    private func activateComposerPrimaryExperienceIfNeeded() {
        guard isComposerPrimaryExperience else { return }
        openComposer(selectionMode: false)
        scheduleInitialComposerDemoIfNeeded()
    }

    private func openQuickEntryComposerOnLaunchIfNeeded() {
        guard hasOpenedInitialComposer == false else { return }
        guard canAutoOpenQuickEntryComposer else {
            showMainMenuIfNeeded()
            return
        }
        hasOpenedInitialComposer = true
        openComposer(selectionMode: false)
    }

    private func scheduleQuickEntryAutoOpenAfterActivationIfNeeded() {
        quickEntryAutoOpenWorkItem?.cancel()
        quickEntryAutoOpenWorkItem = nil

        guard canAutoOpenQuickEntryComposer else {
            showMainMenuIfNeeded()
            quickEntryBackgroundedAt = nil
            return
        }
        guard let quickEntryBackgroundedAt else {
            showMainMenuIfNeeded()
            return
        }

        let elapsed = Date().timeIntervalSince(quickEntryBackgroundedAt)
        let delay = max(0, 10 - elapsed)
        let workItem = DispatchWorkItem {
            guard canAutoOpenQuickEntryComposer else {
                showMainMenuIfNeeded()
                return
            }
            openComposer(selectionMode: false)
        }

        quickEntryAutoOpenWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        self.quickEntryBackgroundedAt = nil
    }

    private func recordQuickEntryBackgroundTransition() {
        guard quickEntryBackgroundedAt == nil else { return }
        quickEntryBackgroundedAt = Date()
        quickEntryAutoOpenWorkItem?.cancel()
        quickEntryAutoOpenWorkItem = nil
    }

    private func showMainMenuIfNeeded() {
        guard isComposerPresented == false else { return }
        isMainMenuPresented = true
        environment.setHomeMainMenuPresented(true)
    }

    private func restoreComposerFocus() {
        guard isComposerPresented else {
            openComposer(selectionMode: false)
            return
        }

        focusComposerInputWithRetries()
        scheduleComposerRevealFallback()
    }

    private func dismissComposerKeyboard() {
        focusComposerWorkItem?.cancel()
        focusComposerWorkItem = nil
        isQuickInputFocused = false
        isNewCategoryNameFocused = false
    }

    private func revealComposerEntrance() {
        guard isComposerPresented else { return }

        revealComposerWorkItem?.cancel()
        revealComposerWorkItem = nil

        guard isComposerVisible == false else {
            composerEntranceOffset = 0
            return
        }

        composerEntranceOffset = -18
        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
            isComposerVisible = true
            composerEntranceOffset = 0
        }
    }

    private func scheduleComposerRevealFallback() {
        revealComposerWorkItem?.cancel()

        let revealWorkItem = DispatchWorkItem {
            revealComposerEntrance()
        }
        revealComposerWorkItem = revealWorkItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + (keyboardHeight > 0 ? 0.08 : 0.55),
            execute: revealWorkItem
        )
    }

    private func focusComposerInputWithRetries() {
        guard isComposerPresented, environment.router.selectedScreen == .home else { return }

        [0.08, 0.28, 0.55].forEach { delay in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard isComposerPresented, environment.router.selectedScreen == .home else { return }
                isQuickInputFocused = true
            }
        }
    }

    private func scheduleInitialComposerDemoIfNeeded() {
        hasInitialComposerDemoRun = true
    }

    private func scheduleParserDemoAfterHint() {
        guard isComposerPresented, isInterfaceIntroActive, isParserDemoHintVisible else { return }

        parserDemoTask?.cancel()
        parserDemoTask = Task {
            try? await Task.sleep(for: .milliseconds(800))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                isParserDemoRunning = true
            }

            await runParserDemoEntry(text: "350 кофе")
            guard Task.isCancelled == false else { return }
            try? await Task.sleep(for: .milliseconds(1_200))
            await clearParserDemoInput()

            await runParserDemoEntry(text: "100000 зарплата")
            guard Task.isCancelled == false else { return }
            try? await Task.sleep(for: .milliseconds(1_200))
            await clearParserDemoInput()

            guard Task.isCancelled == false else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.18)) {
                    isParserDemoHintVisible = false
                }
                isParserDemoRunning = false
                isApplyingParserDemoInput = false
                parserDemoExpectedInput = nil
                viewModel.selectKindAndContinue(.expense)
                isQuickInputFocused = true
            }
        }
    }

    private func runParserDemoEntry(text: String) async {
        await MainActor.run {
            isQuickInputFocused = true
            applyParserDemoInput("")
        }

        var typed = ""
        for character in text {
            guard Task.isCancelled == false else { return }
            typed.append(character)
            await MainActor.run {
                applyParserDemoInput(typed)
            }
            try? await Task.sleep(for: .milliseconds(150))

            if text == "350 кофе", typed == "350" {
                try? await Task.sleep(for: .milliseconds(900))
            } else if text == "100000 зарплата", typed == "100000" {
                try? await Task.sleep(for: .milliseconds(900))
            }
        }
    }

    private func clearParserDemoInput() async {
        while await currentParserDemoInput().isEmpty == false {
            guard Task.isCancelled == false else { return }
            let currentInput = await currentParserDemoInput()
            let shortened = String(currentInput.dropLast())
            await MainActor.run {
                applyParserDemoInput(shortened)
            }
            try? await Task.sleep(for: .milliseconds(80))
        }

        try? await Task.sleep(for: .milliseconds(160))
    }

    @MainActor
    private func currentParserDemoInput() -> String {
        viewModel.rawInput
    }

    private func applyParserDemoInput(_ text: String) {
        parserDemoExpectedInput = text
        isApplyingParserDemoInput = true
        viewModel.rawInput = text
        DispatchQueue.main.async {
            isApplyingParserDemoInput = false
        }
    }

    private func cancelParserDemo(
        transferFocusToUser: Bool,
        clearsInput: Bool = false
    ) {
        guard isParserDemoRunning || isParserDemoHintVisible else { return }
        parserDemoTask?.cancel()
        parserDemoTask = nil
        isParserDemoRunning = false
        isApplyingParserDemoInput = false
        parserDemoExpectedInput = nil
        withAnimation(.easeOut(duration: 0.12)) {
            isParserDemoHintVisible = false
        }
        if clearsInput {
            viewModel.rawInput = ""
            viewModel.selectKindAndContinue(.expense)
        }
        if transferFocusToUser {
            isQuickInputFocused = true
        }
    }

    private func prepareForSceneTransitionAwayFromActive() {
        guard isComposerPresented, environment.router.selectedScreen == .home else { return }

        pauseComposerAnimationWork()
    }

    private func pauseComposerAnimationWork() {
        cancelParserDemo(transferFocusToUser: false, clearsInput: false)
        composerOnboardingTask?.cancel()
        composerOnboardingTask = nil
        onboardingGlowTask?.cancel()
        onboardingGlowTask = nil
        focusComposerWorkItem?.cancel()
        revealComposerWorkItem?.cancel()
        focusComposerWorkItem = nil
        revealComposerWorkItem = nil
    }

    private func restoreComposerAfterActivationIfNeeded() {
        guard environment.router.selectedScreen == .home, isMainMenuPresented == false, isComposerPresented else { return }

        restoreComposerInputFocus()
    }

    private func showValidationFeedback() {
        composerShakeTrigger += 1
        isQuickInputFocused = true
        showComposerBanner(text: environment.copy.incompleteEntryWarning, style: .warning)
    }

    private func showComposerBanner(text: String, style: ComposerBannerStyle) {
        validationBannerText = text
        validationBannerStyle = style

        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            isValidationBannerVisible = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            guard validationBannerText == text else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                isValidationBannerVisible = false
            }
        }
    }

    private func validationBanner(text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: validationBannerStyle.icon)
                .font(.system(size: 16, weight: .black))
                .foregroundStyle(Color.white)

            Text(text)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: validationBannerStyle.gradientColors,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.24), lineWidth: 1)
        )
        .shadow(color: validationBannerStyle.shadowColor.opacity(0.18), radius: 18, y: 8)
    }

    private func refreshQuickAddCTAIfNeeded() {
        guard quickAddCTA.isEmpty else { return }
        refreshQuickAddCTA()
    }

    private func refreshQuickAddCTA() {
        quickAddCTA = environment.copy.randomQuickAddCTA(
            totalEntries: viewModel.transactions.count,
            hasTodayEntry: viewModel.hasTransactionsToday
        )
    }

    private var onboardingCTAActive: Bool {
        false
    }

    private var isInitialOnboardingActive: Bool {
        environment.initialOnboardingStep != nil
    }

    private var canAutoOpenQuickEntryComposer: Bool {
        environment.quickEntryAutoOpenEnabled
            && viewModel.streak.pictureLevel >= 3
            && isInitialOnboardingActive == false
            && isComposerPresented == false
            && environment.router.selectedScreen == .home
            && environment.scenePhase == .active
    }

    private var isInterfaceIntroActive: Bool {
        environment.initialOnboardingStep == .interfaceIntro
    }

    private var isInterfaceIntroAttentionActive: Bool {
        isInterfaceIntroActive && isInterfaceIntroTextFinished && hasInterfaceIntroInteractionStarted == false
    }

    private var isOnboardingComposerCompact: Bool {
        isInterfaceIntroActive && isComposerPresented
    }

    private var isComposerOnboardingVisible: Bool {
        isComposerOnboardingActive
            && isComposerPresented
            && isInterfaceIntroActive
    }

    private var isComposerOnboardingLocked: Bool {
        isComposerOnboardingVisible
            && composerOnboardingStage != .tryIt
            && composerOnboardingStage != .success
    }

    private var isComposerOnboardingTryStep: Bool {
        isComposerOnboardingVisible && composerOnboardingStage == .tryIt
    }

    private var composerOnboardingText: String {
        switch composerOnboardingStage {
        case .first:
            return environment.copy.onboardingComposerStage1
        case .second:
            return environment.copy.onboardingComposerStage2
        case .third:
            return environment.copy.onboardingComposerStage3
        case .tryIt:
            return environment.copy.onboardingComposerTryIt
        case .success:
            return environment.copy.onboardingComposerSuccess
        }
    }

    private var isHomeScreenActive: Bool {
        environment.scenePhase == .active && environment.router.selectedScreen == .home
    }

    private var composerPanelSpacing: CGFloat {
        isOnboardingComposerCompact ? 9 : 14
    }

    private var composerPanelPadding: CGFloat {
        isOnboardingComposerCompact ? 14 : 18
    }

    private var composerChangeTimeUpperHitboxWidth: CGFloat {
        180
    }

    private var composerChangeTimeUpperHitboxHeight: CGFloat {
        28
    }

    private var composerChangeTimeLowerHitboxExpansion: CGFloat {
        12
    }

    private var composerInputFontSize: CGFloat {
        isOnboardingComposerCompact ? 24 : 28
    }

    private var composerCurrencyFont: Font {
        isOnboardingComposerCompact ? .subheadline.weight(.bold) : .headline.weight(.bold)
    }

    private var composerPrimaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.84) : Color.primary.opacity(0.88)
    }

    private var homeLauncherTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.84) : Color.primary.opacity(0.82)
    }

    private var homeLauncherPlaceholderColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.24) : Color.primary.opacity(0.22)
    }

    private var composerSecondaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.56) : Color.primary.opacity(0.58)
    }

    private var composerDividerColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.18) : Color.white.opacity(0.68)
    }

    private var selectedTransactionDateText: String {
        let date = viewModel.selectedTransactionDate
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let timeText = String(format: "%02d:%02d", hour, minute)

        guard calendar.isDateInToday(date) == false else {
            return timeText
        }

        let day = calendar.component(.day, from: date)
        let monthFormatter = DateFormatter()
        monthFormatter.locale = Locale(identifier: environment.appLanguage.localeIdentifier)
        monthFormatter.dateFormat = "LLL"
        let monthText = monthFormatter.string(from: date)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return "\(day) \(monthText), \(timeText)"
    }

    private var homeCategoryIcons: [String] {
        [
            "square.grid.2x2.fill",
            "fork.knife",
            "car.fill",
            "house.fill",
            "cart.fill",
            "bag.fill",
            "bolt.fill",
            "heart.fill",
            "gift.fill",
            "creditcard.fill",
            "airplane",
            "graduationcap.fill",
            "dollarsign.circle.fill",
            "briefcase.fill",
            "gamecontroller.fill",
            "cup.and.saucer.fill"
        ]
    }

    private var homeCategoryColors: [String] {
        [
            "#2A9D8F",
            "#F4A261",
            "#E76F51",
            "#E63946",
            "#457B9D",
            "#6D597A",
            "#3A86FF",
            "#06D6A0",
            "#FFBE0B",
            "#FB5607"
        ]
    }

    private var categoryCreationPresetColors: [String] {
        Array(homeCategoryColors.dropLast(2))
    }

    private var newCategoryCustomColorBinding: Binding<Color> {
        Binding(
            get: {
                newCategoryCustomColor
            },
            set: { color in
                newCategoryCustomColor = color
                if let hexString = color.hexString {
                    newCategoryColorHex = hexString
                }
            }
        )
    }

    private var composerOverflowPanelHeight: CGFloat {
        let visibleRows = min(composerDropdownCategories.count + 1, 4)
        let rowSpacing: CGFloat = 8
        let verticalPadding: CGFloat = 20

        return CGFloat(visibleRows) * composerOverflowRowHeight
            + CGFloat(max(visibleRows - 1, 0)) * rowSpacing
            + verticalPadding
    }

    private var composerOverflowRowHeight: CGFloat {
        isOnboardingComposerCompact ? 42 : 48
    }

    private var composerCategoryTileWidth: CGFloat {
        isOnboardingComposerCompact ? 70 : 76
    }

    private var composerCategoryTileHeight: CGFloat {
        isOnboardingComposerCompact ? 48 : 56
    }

    private var composerCategoryTileSpacing: CGFloat {
        isOnboardingComposerCompact ? 7 : 8
    }

    private var composerOverflowPanelWidth: CGFloat {
        248
    }

    private func startOnboardingCTAGlowIfNeeded() {
        onboardingGlowTask?.cancel()
        onboardingGlowTask = nil

        guard onboardingCTAActive else {
            onboardingCTAAccentOpacity = 0.2
            onboardingCTAUnderlineScale = 0.88
            return
        }

        onboardingCTAAccentOpacity = 0.28
        onboardingCTAUnderlineScale = 0.84
        guard isHomeScreenActive else { return }

        onboardingGlowTask = Task {
            while !Task.isCancelled {
                await MainActor.run {
                    onboardingCTAAccentOpacity = 0.28
                    onboardingCTAUnderlineScale = 0.84
                    withAnimation(.easeInOut(duration: 1.05)) {
                        onboardingCTAAccentOpacity = 1
                        onboardingCTAUnderlineScale = 1.02
                    }
                }

                try? await Task.sleep(for: .milliseconds(1_050))

                guard Task.isCancelled == false else { return }

                await MainActor.run {
                    withAnimation(.easeInOut(duration: 1.15)) {
                        onboardingCTAAccentOpacity = 0.36
                        onboardingCTAUnderlineScale = 0.9
                    }
                }

                try? await Task.sleep(for: .milliseconds(1_150))
            }
        }
    }

    private func refreshStreakCardMessageIfNeeded() {
        guard streakCardMessage.isEmpty else { return }
        refreshStreakCardMessage()
    }

    private func refreshStreakCardMessage() {
        streakCardMessage = environment.copy.randomStreakCardMessage(
            streakCount: viewModel.streakCount,
            hasTodayEntry: viewModel.hasTransactionsToday
        )
    }

    private func triggerIgguMessageAnimation() {
        igguMessageAnimationTrigger += 1
    }

    private func igguMessageFontSize(screenHeight: CGFloat, text: String) -> CGFloat {
        let baseSize = min(max(screenHeight * 0.024, 14), 19)

        switch text.count {
        case 0...90:
            return baseSize
        case 91...140:
            return max(baseSize - 2, 13)
        case 141...190:
            return max(baseSize - 4, 12)
        default:
            return max(baseSize - 5, 11)
        }
    }

    private func updateInterfaceIntroPulse() {
        guard isInterfaceIntroAttentionActive, isHomeScreenActive else {
            withAnimation(.easeOut(duration: 0.18)) {
                interfaceIntroPulseScale = 1
            }
            return
        }

        withAnimation(.easeInOut(duration: 0.82).repeatForever(autoreverses: true)) {
            interfaceIntroPulseScale = 1.035
        }
    }

    private func handleInterfaceIntroInteractionIfNeeded() {
        guard isInterfaceIntroActive else { return }
        withAnimation(.easeOut(duration: 0.16)) {
            hasInterfaceIntroInteractionStarted = true
            interfaceIntroPulseScale = 1
        }
    }

    private func completeInterfaceIntroIfNeeded() {
        guard isInterfaceIntroActive else { return }
        environment.completeInitialInterfaceIntro()
    }
}

private struct HomeInterfaceIntroTypewriterSegment: Hashable {
    let text: String
    let pauseAfterMilliseconds: UInt64
}

private struct HomeInterfaceIntroTypewriterText: View {
    let segments: [HomeInterfaceIntroTypewriterSegment]
    let animationTrigger: Int
    let font: Font
    let color: Color
    var lineSpacing: CGFloat = 0
    var onFinished: (() -> Void)?

    @State private var displayedText = ""

    private var fullText: String {
        segments.map(\.text).joined()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(fullText)
                .font(font)
                .lineSpacing(lineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()

            Text(displayedText)
                .font(font)
                .foregroundStyle(color)
                .lineSpacing(lineSpacing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: "\(animationTrigger)-\(fullText)") {
            await animateTyping()
        }
    }

    private func animateTyping() async {
        displayedText = ""

        for segment in segments {
            for character in segment.text {
                guard Task.isCancelled == false else { return }
                displayedText.append(character)
                try? await Task.sleep(for: .milliseconds(delay(for: character)))
            }

            if segment.pauseAfterMilliseconds > 0 {
                try? await Task.sleep(for: .milliseconds(segment.pauseAfterMilliseconds))
            }
        }

        guard Task.isCancelled == false else { return }
        await MainActor.run {
            onFinished?()
        }
    }

    private func delay(for character: Character) -> UInt64 {
        if character.isWhitespace {
            return 80
        }

        if [".", ",", "—", "-", "!", "?", ":", ";"].contains(String(character)) {
            return 200
        }

        return 40
    }
}

private struct IgguSavedTransactionToast: View {
    let text: String
    let trigger: Int
    let bottomPadding: CGFloat
    let onDismiss: () -> Void

    @State private var displayedText = ""
    @State private var phase: Phase = .typing
    @State private var dismissTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { _ in
            ZStack(alignment: .bottom) {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .onTapGesture {
                        handleTap()
                    }

                toastCard
                    .padding(.horizontal, 18)
                    .padding(.bottom, bottomPadding)
            }
        }
        .task(id: "\(trigger)-\(text)") {
            await runTypingAnimation()
        }
        .onDisappear {
            dismissTask?.cancel()
            dismissTask = nil
        }
    }

    private var toastCard: some View {
        HStack(alignment: .center, spacing: 12) {
            IguanaReplyMark()
                .frame(width: 34, height: 34)

            Text(displayedText)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.12, green: 0.20, blue: 0.17))
                .lineLimit(2)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.82), lineWidth: 1)
        )
        .shadow(color: AppPalette.orange.opacity(0.16), radius: 22, x: 0, y: 12)
    }

    @MainActor
    private func runTypingAnimation() async {
        dismissTask?.cancel()
        dismissTask = nil
        displayedText = ""
        phase = .typing

        for character in text {
            guard Task.isCancelled == false, phase == .typing else { return }
            displayedText.append(character)
            try? await Task.sleep(for: .milliseconds(delay(for: character)))
        }

        guard Task.isCancelled == false, phase == .typing else { return }
        phase = .waiting
        scheduleDismissDelay()
    }

    @MainActor
    private func handleTap() {
        switch phase {
        case .typing:
            displayedText = text
            phase = .waiting
            scheduleDismissDelay()
        case .waiting:
            dismissTask?.cancel()
            dismissTask = nil
            phase = .dismissed
            onDismiss()
        case .dismissed:
            break
        }
    }

    @MainActor
    private func scheduleDismissDelay() {
        dismissTask?.cancel()
        dismissTask = Task {
            try? await Task.sleep(for: .milliseconds(1500))
            guard Task.isCancelled == false else { return }
            await MainActor.run {
                guard phase == .waiting else { return }
                phase = .dismissed
                onDismiss()
            }
        }
    }

    private func delay(for character: Character) -> UInt64 {
        if character.isWhitespace {
            return 45
        }

        if [".", ",", "-", "!", "?", ":", ";"].contains(String(character)) {
            return 120
        }

        return 28
    }

    private enum Phase {
        case typing
        case waiting
        case dismissed
    }
}

private enum ComposerBannerStyle {
    case warning
    case tutorial

    var icon: String {
        switch self {
        case .warning:
            return "exclamationmark.triangle.fill"
        case .tutorial:
            return "sparkles"
        }
    }

    var gradientColors: [Color] {
        switch self {
        case .warning:
            return [AppPalette.redStart.opacity(0.96), AppPalette.orangeEnd.opacity(0.92)]
        case .tutorial:
            return [AppPalette.greenStart.opacity(0.96), AppPalette.tealEnd.opacity(0.92)]
        }
    }

    var shadowColor: Color {
        switch self {
        case .warning:
            return AppPalette.red
        case .tutorial:
            return AppPalette.green
        }
    }
}

private enum ComposerOnboardingStage {
    case first
    case second
    case third
    case tryIt
    case success
}

private struct EqualHeightHStackLayout: Layout {
    let spacing: CGFloat

    init(spacing: CGFloat = 0) {
        self.spacing = spacing
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Void
    ) -> CGSize {
        guard subviews.isEmpty == false else { return .zero }

        let availableWidth = proposal.width ?? 0
        let totalSpacing = spacing * CGFloat(max(subviews.count - 1, 0))
        let itemWidth = availableWidth > 0
            ? max((availableWidth - totalSpacing) / CGFloat(subviews.count), 0)
            : nil

        let sizes = subviews.map { subview in
            subview.sizeThatFits(
                ProposedViewSize(
                    width: itemWidth,
                    height: proposal.height
                )
            )
        }

        let maxHeight = sizes.map(\.height).max() ?? 0
        let measuredWidth = sizes.map(\.width).reduce(0, +) + totalSpacing
        let finalWidth = proposal.width ?? measuredWidth

        return CGSize(width: finalWidth, height: maxHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Void
    ) {
        guard subviews.isEmpty == false else { return }

        let totalSpacing = spacing * CGFloat(max(subviews.count - 1, 0))
        let itemWidth = max((bounds.width - totalSpacing) / CGFloat(subviews.count), 0)
        var currentX = bounds.minX

        for subview in subviews {
            subview.place(
                at: CGPoint(x: currentX, y: bounds.minY),
                proposal: ProposedViewSize(width: itemWidth, height: bounds.height)
            )
            currentX += itemWidth + spacing
        }
    }
}

private struct HomeShakeEffect: GeometryEffect {
    var trigger: CGFloat

    var animatableData: CGFloat {
        get { trigger }
        set { trigger = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = sin(trigger * .pi * 4) * 10
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

private enum HomeStatTileStyle {
    case `default`
    case streak

    var valueFontSize: CGFloat {
        switch self {
        case .default:
            return 28
        case .streak:
            return 36
        }
    }

    var valueColor: Color {
        switch self {
        case .default:
            return Color(red: 0.12, green: 0.20, blue: 0.17)
        case .streak:
            return .white
        }
    }

    func subtitleColor(colorScheme: ColorScheme) -> Color {
        switch self {
        case .default:
            return colorScheme == .dark ? Color.black.opacity(0.56) : Color.primary.opacity(0.46)
        case .streak:
            return Color.white.opacity(0.92)
        }
    }

    var borderColor: Color {
        switch self {
        case .default:
            return Color.white.opacity(0.72)
        case .streak:
            return Color.white.opacity(0.24)
        }
    }

    var valueGlowColor: Color {
        switch self {
        case .default:
            return .clear
        case .streak:
            return Color.white
        }
    }

    func captionColor(tint: Color) -> Color {
        switch self {
        case .default:
            return tint.opacity(0.80)
        case .streak:
            return Color.white.opacity(0.80)
        }
    }

    func backgroundFill(tint: Color) -> Color {
        switch self {
        case .default:
            return Color.white.opacity(0.62)
        case .streak:
            return tint
        }
    }

    func shadowColor(tint: Color) -> Color {
        switch self {
        case .default:
            return tint.opacity(0.08)
        case .streak:
            return tint.opacity(0.22)
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView(viewModel: HomeViewModel(container: .makePreview()))
            .environmentObject(AppEnvironment.bootstrap())
    }
}
