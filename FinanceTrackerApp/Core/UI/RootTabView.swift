import Charts
import SwiftUI
import UIKit

struct RootTabView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @StateObject private var screenModels = RootScreenModels()
    @State private var isAnalyzePaletteOpen = false
    @State private var dragSelectedAnalyzeScreen: AppScreen?
    @State private var isAnalyzeDragSelecting = false
    @State private var analyzeToolFrames: [AppScreen: CGRect] = [:]
    @State private var isManagementPaletteOpen = false
    @State private var dragSelectedManagementScreen: AppScreen?
    @State private var isManagementDragSelecting = false
    @State private var managementToolFrames: [AppScreen: CGRect] = [:]
    @State private var isAddMenuOpen = false
    @State private var shouldIgnoreNextAddTap = false
    @State private var dragSelectedAddKind: QuickTransactionKind?
    @State private var isAddDragSelecting = false
    @State private var addMenuItemFrames: [QuickTransactionKind: CGRect] = [:]
    @State private var onboardingAnimationTrigger = 0
    @State private var manifestSlideIndex = 0
    @State private var manifestSlideProgress: CGFloat = 0
    @State private var isManifestTextVisible = true
    @State private var isManifestGoButtonVisible = false
    @State private var bigPictureScrollResetTrigger = 0
    @State private var onboardingCurrencySearchText = ""
    @State private var selectedOnboardingCurrencyCode = ""
    @State private var isWelcomeButtonVisible = false
    @State private var isCurrencyBodyVisible = false
    @State private var isCurrencyListVisible = false
    @State private var isCurrencyDoneButtonVisible = false
    @State private var isNotificationsPrimaryButtonVisible = false
    @State private var isNotificationsSkipButtonVisible = false
    @State private var sceneInactiveDate: Date?
    @FocusState private var isOnboardingCurrencySearchFocused: Bool

    private let managementTools: [AnalyzeTool] = []
    private let analyzeTools: [AnalyzeTool] = [
        AnalyzeTool(screen: .history, systemImage: "clock.arrow.circlepath", tint: AppPalette.teal),
        AnalyzeTool(screen: .overview, systemImage: "square.grid.2x2.fill", tint: AppPalette.purple)
    ]

    private var managementCarouselTabs: [AnalyzeTool] { [] }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                rootBackground

                currentScreen
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .ignoresSafeArea()

                if isAnalyzePaletteOpen || isManagementPaletteOpen || isAddMenuOpen {
                    dismissBackdrop
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .zIndex(1)
                }

                if isManagementPaletteOpen {
                    VStack {
                        Spacer(minLength: 0)

                        HStack {
                            Spacer(minLength: 0)
                            managementPalette
                        }
                        .padding(.leading, 22)
                        .padding(.trailing, 22)
                        .padding(.bottom, 94)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
                }

                if isAnalyzePaletteOpen {
                    VStack {
                        Spacer(minLength: 0)

                        HStack {
                            analyzePalette
                            Spacer(minLength: 0)
                        }
                        .padding(.leading, 22)
                        .padding(.trailing, 22)
                        .padding(.bottom, 94)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
                }

                if isAddMenuOpen {
                    VStack {
                        Spacer(minLength: 0)

                        addKindMenu
                            .padding(.horizontal, 32)
                            .padding(.bottom, 94)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
                }

                if shouldShowBottomNavigation {
                    VStack {
                        Spacer(minLength: 0)

                        bottomNavigation
                            .padding(.horizontal, 20)
                            .padding(.bottom, 24)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .zIndex(3)
                }

                if environment.initialOnboardingStep != nil && environment.initialOnboardingStep != .interfaceIntro {
                    initialOnboardingOverlay
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .zIndex(20)
                }
            }
            .coordinateSpace(name: "RootTabViewSpace")
            .onPreferenceChange(ManagementToolFramePreferenceKey.self) { frames in
                managementToolFrames = frames
            }
            .onPreferenceChange(AnalyzeToolFramePreferenceKey.self) { frames in
                analyzeToolFrames = frames
            }
            .onPreferenceChange(AddMenuItemFramePreferenceKey.self) { frames in
                addMenuItemFrames = frames
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(rootBackground)
        .ignoresSafeArea()
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: isAnalyzePaletteOpen)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: isManagementPaletteOpen)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: isAddMenuOpen)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            prepareForSceneTransitionAwayFromActive()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            restoreAfterSceneActivationIfNeeded()
        }
        .onChange(of: environment.scenePhase) { _, newPhase in
            guard newPhase != .active else {
                restoreAfterSceneActivationIfNeeded()
                return
            }
            prepareForSceneTransitionAwayFromActive()
        }
        .onChange(of: environment.router.selectedScreen) { oldScreen, newScreen in
            guard oldScreen != .overview, newScreen == .overview else { return }
            bigPictureScrollResetTrigger += 1
        }
        .onAppear {
            onboardingAnimationTrigger += 1
            selectedOnboardingCurrencyCode = ""
            resetInitialOnboardingAnimationState(for: environment.initialOnboardingStep)
        }
        .onChange(of: environment.initialOnboardingStep) { _, newValue in
            onboardingAnimationTrigger += 1
            resetInitialOnboardingAnimationState(for: newValue)

            if newValue == .currency {
                selectedOnboardingCurrencyCode = ""
            }
        }
    }

    private var initialOnboardingOverlay: some View {
        ZStack {
            onboardingLightBackground
                .ignoresSafeArea()

            switch environment.initialOnboardingStep {
            case .welcome:
                onboardingWelcomeStep
            case .manifest:
                onboardingManifestStep
            case .currency:
                onboardingCurrencyStep
            case .notifications:
                onboardingNotificationsStep
            case .interfaceIntro:
                EmptyView()
            case nil:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .preferredColorScheme(.light)
    }

    private var onboardingLightBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.945, green: 0.961, blue: 0.976),
                    Color(red: 0.871, green: 0.898, blue: 0.969),
                    Color(red: 0.796, green: 0.835, blue: 0.961)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(Color(red: 0.227, green: 0.525, blue: 1.0).opacity(0.10))
                .frame(width: 320, height: 320)
                .blur(radius: 38)
                .offset(x: -150, y: -240)

            Circle()
                .fill(Color(red: 0.482, green: 0.380, blue: 1.0).opacity(0.10))
                .frame(width: 340, height: 340)
                .blur(radius: 42)
                .offset(x: 160, y: 300)
        }
    }

    private var onboardingPrimaryTextColor: Color {
        Color(red: 0.10, green: 0.13, blue: 0.17)
    }

    private var onboardingSecondaryTextColor: Color {
        Color(red: 0.34, green: 0.39, blue: 0.48)
    }

    private var onboardingMutedTextColor: Color {
        Color(red: 0.52, green: 0.57, blue: 0.66)
    }

    private var onboardingWelcomeStep: some View {
        onboardingStepContainer {
            VStack(spacing: 26) {
                onboardingIgguIcon

                OnboardingTimelineTypewriterText(
                    segments: [
                        .init(text: environment.copy.onboardingWelcomeHello, pauseAfterMilliseconds: 650),
                        .init(text: "\n\(environment.copy.onboardingWelcomeIggu)", pauseAfterMilliseconds: 800),
                        .init(text: "\n\n\(environment.copy.onboardingWelcomeMoneyLine)", pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingWelcomeWell)", pauseAfterMilliseconds: 520),
                        .init(text: " \(environment.copy.onboardingWelcomeHelpWatch)", pauseAfterMilliseconds: 520),
                        .init(text: " - \(environment.copy.onboardingWelcomeUserInCharge)", pauseAfterMilliseconds: 750),
                        .init(text: "\n\(environment.copy.onboardingWelcomeQuestion)", pauseAfterMilliseconds: 1_500)
                    ],
                    animationTrigger: onboardingAnimationTrigger,
                    font: .system(size: 24, weight: .black, design: .rounded),
                    color: onboardingPrimaryTextColor,
                    textAlignment: .center,
                    lineSpacing: 6,
                    millisecondsPerCharacter: 72,
                    onFinished: {
                        withAnimation(.easeOut(duration: 0.28)) {
                            isWelcomeButtonVisible = true
                        }
                    }
                )
                .fixedSize(horizontal: false, vertical: true)

                onboardingPrimaryButton(title: environment.copy.onboardingWelcomeButton) {
                    environment.advanceInitialOnboardingFromWelcome()
                }
                .opacity(isWelcomeButtonVisible ? 1 : 0)
                .allowsHitTesting(isWelcomeButtonVisible)
            }
            .frame(maxWidth: 340)
        }
    }

    private var onboardingIgguIcon: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.82))
                .frame(width: 72, height: 72)
                .shadow(color: AppPalette.orange.opacity(0.14), radius: 18, y: 10)

            IguanaMark()
                .frame(width: 46, height: 46)
        }
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.76), lineWidth: 1)
        )
    }

    private var onboardingManifestStep: some View {
        onboardingStepContainer {
            VStack(spacing: 28) {
                Spacer(minLength: 0)

                onboardingManifestText
                    .frame(maxWidth: 360)
                    .opacity(isManifestTextVisible ? 1 : 0)
                    .contentShape(Rectangle())

                Spacer(minLength: 0)

                VStack(spacing: 24) {
                    onboardingManifestProgressDots

                    onboardingPrimaryButton(title: environment.copy.onboardingManifestButton) {
                        environment.completeInitialOnboardingManifest()
                    }
                    .opacity(isManifestGoButtonVisible ? 1 : 0)
                    .allowsHitTesting(isManifestGoButtonVisible)
                }
            }
            .frame(maxWidth: 390)
            .contentShape(Rectangle())
            .onTapGesture {
                advanceManifestSlideFromUserTap()
            }
            .task(id: "\(onboardingAnimationTrigger)-\(manifestSlideIndex)") {
                await runManifestSlide()
            }
        }
    }

    @ViewBuilder
    private var onboardingManifestText: some View {
        switch manifestSlideIndex {
        case 1:
            OnboardingTimelineTypewriterText(
                segments: onboardingManifestSlide2Segments,
                animationTrigger: onboardingAnimationTrigger + manifestSlideIndex,
                font: .system(size: 29, weight: .black, design: .rounded),
                color: onboardingPrimaryTextColor,
                textAlignment: .center,
                lineSpacing: 8,
                millisecondsPerCharacter: 0
            )
            .fixedSize(horizontal: false, vertical: true)
        default:
            OnboardingTypewriterText(
                text: onboardingManifestSlideText,
                animationTrigger: onboardingAnimationTrigger + manifestSlideIndex,
                font: .system(size: 29, weight: .black, design: .rounded),
                color: onboardingPrimaryTextColor,
                textAlignment: .center,
                lineSpacing: 8,
                millisecondsPerCharacter: 46
            )
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var onboardingManifestProgressDots: some View {
        HStack(spacing: 9) {
            ForEach(0..<4, id: \.self) { index in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(onboardingMutedTextColor.opacity(0.22))

                    Capsule(style: .continuous)
                        .fill(AppPalette.teal)
                        .scaleEffect(x: manifestDotProgress(for: index), y: 1, anchor: .leading)
                }
                .frame(width: 34, height: 6)
                .clipShape(Capsule(style: .continuous))
            }
        }
    }

    private var onboardingManifestSlideText: String {
        switch manifestSlideIndex {
        case 0:
            return environment.copy.onboardingManifestSlide1
        case 2:
            return environment.copy.onboardingManifestSlide3
        case 3:
            return environment.copy.onboardingManifestSlide4
        default:
            return onboardingManifestSlide2Segments.map(\.text).joined()
        }
    }

    private var onboardingManifestSlide2Segments: [OnboardingTypewriterSegment] {
        [
            .init(text: environment.copy.onboardingManifestSlide2Line1, pauseAfterMilliseconds: 400),
            .init(text: "\n\(environment.copy.onboardingManifestSlide2Line2)", pauseAfterMilliseconds: 400),
            .init(text: "\n\(environment.copy.onboardingManifestSlide2Line3)", pauseAfterMilliseconds: 400),
            .init(text: "\n\(environment.copy.onboardingManifestSlide2Line4)", pauseAfterMilliseconds: 0)
        ]
    }

    private var onboardingCurrencyStep: some View {
        onboardingStepContainer(centersVertically: false) {
            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    OnboardingTypewriterText(
                        text: environment.copy.onboardingCurrencyTitle,
                        animationTrigger: onboardingAnimationTrigger,
                        font: .system(size: 31, weight: .black, design: .rounded),
                        color: onboardingPrimaryTextColor,
                        textAlignment: .center,
                        millisecondsPerCharacter: 72,
                        pauseAfterMilliseconds: 650,
                        onFinished: {
                            withAnimation(.easeOut(duration: 0.26)) {
                                isCurrencyBodyVisible = true
                            }

                            Task {
                                try? await Task.sleep(for: .milliseconds(200))
                                guard Task.isCancelled == false else { return }
                                await MainActor.run {
                                    withAnimation(.easeOut(duration: 0.34)) {
                                        isCurrencyListVisible = true
                                    }
                                }
                            }
                        }
                    )
                    .fixedSize(horizontal: false, vertical: true)

                    Text(environment.copy.onboardingCurrencyBody)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(onboardingSecondaryTextColor)
                        .multilineTextAlignment(.center)
                        .opacity(isCurrencyBodyVisible ? 1 : 0)
                }
                .padding(.top, 18)

                onboardingCurrencySearchField
                    .opacity(isCurrencyListVisible ? 1 : 0)
                    .offset(y: isCurrencyListVisible ? 0 : -8)

                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredOnboardingCurrencies) { currency in
                            onboardingCurrencyRow(currency)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollDismissesKeyboard(.immediately)
                .frame(maxHeight: 390)
                .opacity(isCurrencyListVisible ? 1 : 0)
                .offset(y: isCurrencyListVisible ? 0 : -12)

                onboardingPrimaryButton(title: environment.copy.onboardingCurrencyButton) {
                    dismissOnboardingKeyboard()
                    environment.completeInitialOnboardingCurrency(resolvedSelectedOnboardingCurrencyCode)
                }
                .opacity(isCurrencyDoneButtonVisible ? 1 : 0)
                .allowsHitTesting(isCurrencyDoneButtonVisible)
            }
            .frame(maxWidth: 380)
        }
    }

    private var onboardingNotificationsStep: some View {
        onboardingStepContainer {
            VStack(spacing: 24) {
                OnboardingTimelineTypewriterText(
                    segments: [
                        .init(text: environment.copy.onboardingNotificationsTitle, pauseAfterMilliseconds: 700),
                        .init(text: "\n\(environment.copy.onboardingNotificationsForgetLine)", pauseAfterMilliseconds: 1_350),
                        .init(text: "\n\(environment.copy.onboardingNotificationsCheckedLine)", pauseAfterMilliseconds: 800)
                    ],
                    animationTrigger: onboardingAnimationTrigger,
                    font: .system(size: 24, weight: .black, design: .rounded),
                    color: onboardingPrimaryTextColor,
                    textAlignment: .center,
                    lineSpacing: 6,
                    millisecondsPerCharacter: 72,
                    onFinished: {
                        withAnimation(.easeOut(duration: 0.28)) {
                            isNotificationsPrimaryButtonVisible = true
                        }

                        Task {
                            try? await Task.sleep(for: .seconds(3))
                            guard Task.isCancelled == false else { return }
                            await MainActor.run {
                                withAnimation(.easeOut(duration: 0.24)) {
                                    isNotificationsSkipButtonVisible = true
                                }
                            }
                        }
                    }
                )
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 12) {
                    onboardingPrimaryButton(title: environment.copy.onboardingNotificationsButton) {
                        environment.requestInitialOnboardingNotifications()
                    }
                    .opacity(isNotificationsPrimaryButtonVisible ? 1 : 0)
                    .allowsHitTesting(isNotificationsPrimaryButtonVisible)

                    Button {
                        environment.skipInitialOnboardingNotifications()
                    } label: {
                        Text(environment.copy.onboardingNotificationsSkip)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(onboardingMutedTextColor.opacity(0.72))
                    }
                    .buttonStyle(.plain)
                    .opacity(isNotificationsSkipButtonVisible ? 1 : 0)
                    .allowsHitTesting(isNotificationsSkipButtonVisible)
                }
            }
            .frame(maxWidth: 340)
        }
    }

    private func onboardingStepContainer<Content: View>(
        centersVertically: Bool = true,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack {
            if centersVertically {
                Spacer(minLength: 0)
            }

            content()
                .padding(.horizontal, 24)

            Spacer(minLength: 0)
        }
        .padding(.top, 64)
        .padding(.bottom, 42)
    }

    private func onboardingPrimaryButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    Capsule(style: .continuous)
                        .fill(AppPalette.orangeGradient)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.62), lineWidth: 1)
                )
                .shadow(color: AppPalette.orange.opacity(0.18), radius: 18, y: 10)
        }
        .buttonStyle(.plain)
    }

    private var onboardingCurrencySearchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(onboardingMutedTextColor)

            TextField(environment.copy.onboardingCurrencySearchPlaceholder, text: $onboardingCurrencySearchText)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(Color.black)
                .focused($isOnboardingCurrencySearchFocused)
                .submitLabel(.done)
                .onSubmit {
                    dismissOnboardingKeyboard()
                }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()

                        Button(environment.copy.doneTitle) {
                            dismissOnboardingKeyboard()
                        }
                    }
                }
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.84), lineWidth: 1)
        )
    }

    private func onboardingCurrencyRow(_ currency: OnboardingCurrencyOption) -> some View {
        let isSelected = currency.code == selectedOnboardingCurrencyCode

        return Button {
            dismissOnboardingKeyboard()
            selectedOnboardingCurrencyCode = currency.code
            withAnimation(.easeOut(duration: 0.24)) {
                isCurrencyDoneButtonVisible = true
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(currency.code)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(onboardingPrimaryTextColor)

                    Text(currency.name)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(onboardingSecondaryTextColor)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(isSelected ? AppPalette.teal : onboardingMutedTextColor.opacity(0.54))
            }
            .padding(.horizontal, 16)
            .frame(height: 62)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? AppPalette.teal.opacity(0.12) : Color.white.opacity(0.58))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? AppPalette.teal.opacity(0.48) : Color.white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var filteredOnboardingCurrencies: [OnboardingCurrencyOption] {
        let currencies = SettingsViewModel.supportedCurrencies
            .map { OnboardingCurrencyOption(code: $0, name: onboardingCurrencyDisplayName(for: $0)) }
            .sorted {
                if $0.name == $1.name {
                    return $0.code < $1.code
                }

                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }

        let trimmedSearch = onboardingCurrencySearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return currencies }
        return currencies.filter { currency in
            currency.code.localizedCaseInsensitiveContains(trimmedSearch)
                || currency.name.localizedCaseInsensitiveContains(trimmedSearch)
        }
    }

    private var resolvedSelectedOnboardingCurrencyCode: String {
        selectedOnboardingCurrencyCode.isEmpty ? environment.userProfile.baseCurrency : selectedOnboardingCurrencyCode
    }

    private func onboardingCurrencyDisplayName(for code: String) -> String {
        if code.uppercased() == "USDT" {
            return "Tether USD"
        }

        let locale = Locale(identifier: environment.appLanguage.localeIdentifier)
        return locale.localizedString(forCurrencyCode: code) ?? code
    }

    private func dismissOnboardingKeyboard() {
        isOnboardingCurrencySearchFocused = false
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func resetInitialOnboardingAnimationState(for step: AppEnvironment.InitialOnboardingStep?) {
        isWelcomeButtonVisible = false
        isManifestTextVisible = true
        isManifestGoButtonVisible = false
        manifestSlideProgress = 0
        isCurrencyBodyVisible = false
        isCurrencyListVisible = false
        isCurrencyDoneButtonVisible = false
        isNotificationsPrimaryButtonVisible = false
        isNotificationsSkipButtonVisible = false

        if step == .manifest {
            manifestSlideIndex = 0
        }

        if step == .currency {
            onboardingCurrencySearchText = ""
            dismissOnboardingKeyboard()
        }
    }

    private func manifestDotProgress(for index: Int) -> CGFloat {
        if index < manifestSlideIndex {
            return 1
        }

        if index == manifestSlideIndex {
            return manifestSlideProgress
        }

        return 0
    }

    private func runManifestSlide() async {
        await MainActor.run {
            manifestSlideProgress = 0
        }

        await MainActor.run {
            withAnimation(.linear(duration: manifestSlideDuration)) {
                manifestSlideProgress = 1
            }
        }

        try? await Task.sleep(for: .milliseconds(Int(manifestSlideDuration * 1_000)))
        guard Task.isCancelled == false else { return }

        await MainActor.run {
            if manifestSlideIndex < 3 {
                advanceManifestSlide()
            } else {
                withAnimation(.easeOut(duration: 0.28)) {
                    isManifestGoButtonVisible = true
                }
            }
        }
    }

    private func advanceManifestSlideFromUserTap() {
        guard isManifestGoButtonVisible == false else { return }
        guard isManifestTextVisible else { return }

        if manifestSlideIndex == 3 {
            withAnimation(.easeOut(duration: 0.22)) {
                manifestSlideProgress = 1
                isManifestGoButtonVisible = true
            }
            return
        }

        advanceManifestSlide()
    }

    private func advanceManifestSlide() {
        guard manifestSlideIndex < 3 else { return }

        withAnimation(.easeOut(duration: 0.20)) {
            isManifestTextVisible = false
        }

        Task {
            try? await Task.sleep(for: .milliseconds(200))
            guard Task.isCancelled == false else { return }

            await MainActor.run {
                manifestSlideIndex += 1
                manifestSlideProgress = 0
                withAnimation(.easeOut(duration: 0.22)) {
                    isManifestTextVisible = true
                }
            }
        }
    }

    private var manifestSlideDuration: Double {
        2.8
    }

    private var rootBackground: some View {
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

    @ViewBuilder
    private var currentScreen: some View {
        ZStack {
            screenLayer(.home) {
                HomeView(viewModel: screenModels.home(container: environment.container))
            }

            screenLayer(.history) {
                HistoryView(viewModel: screenModels.history(container: environment.container))
            }

            screenLayer(.overview) {
                BigPictureView(
                    copy: environment.copy,
                    transactions: environment.container.transactionStore.transactions,
                    categories: environment.container.transactionStore.categories,
                    scrollResetTrigger: bigPictureScrollResetTrigger
                )
            }

            screenLayer(.proAnalysis) {
                ProAnalysisView(
                    copy: environment.copy,
                    transactions: environment.container.transactionStore.transactions,
                    categories: environment.container.transactionStore.categories
                )
            }

            screenLayer(.settings) {
                SettingsView(
                    viewModel: screenModels.settings(
                        container: environment.container,
                        currentLanguage: environment.appLanguage
                    )
                )
            }
        }
    }

    private func screenLayer<Content: View>(
        _ screen: AppScreen,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isVisible = environment.router.selectedScreen == screen

        return content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(isVisible ? 1 : 0.001)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(isVisible == false)
            .zIndex(isVisible ? 1 : 0)
    }

    private var shouldShowBottomNavigation: Bool {
        environment.isHomeMainMenuPresented
            || environment.router.selectedScreen == .history
            || environment.router.selectedScreen == .overview
            || environment.router.selectedScreen == .settings
    }

    private var simpleFooter: some View {
        Button {
            environment.router.open(.home)
            closeFloatingMenus()
        } label: {
            Text(environment.copy.back)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.88))
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.ultraThinMaterial)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.66), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.08), radius: 16, y: 8)
        }
        .buttonStyle(.plain)
        .frame(height: 64)
    }

    private var bottomNavigation: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 20) {
                historyButton
                Color.clear
                    .frame(maxWidth: .infinity)
                accountButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(height: 72)
            .background {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.66), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.08), radius: 16, y: 8)

            primaryActionButton
                .offset(y: -2)
                .zIndex(1)
        }
        .frame(height: 78)
    }

    private var primaryActionButton: some View {
        Button {
            guard !shouldIgnoreNextAddTap else {
                shouldIgnoreNextAddTap = false
                return
            }

            environment.router.open(.home)
            environment.setHomeMainMenuPresented(true)
            isAnalyzePaletteOpen = false
            isManagementPaletteOpen = false
            isAddMenuOpen = false
            resetAddDragSelection()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                Text(environment.copy.add)
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.white)
            .frame(width: 66, height: 66)
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.tealStart, AppPalette.tealEnd],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .shadow(color: AppPalette.teal.opacity(0.35), radius: 18, y: 10)
        }
        .buttonStyle(.plain)
        .offset(y: -10)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.42)
                .onEnded { _ in
                    shouldIgnoreNextAddTap = true
                    isAnalyzePaletteOpen = false
                    isManagementPaletteOpen = false
                    isAddMenuOpen = true
                    resetAddDragSelection()
                }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 22, coordinateSpace: .named("RootTabViewSpace"))
                .onChanged { drag in
                    guard drag.translation.height < -28 else { return }

                    shouldIgnoreNextAddTap = true
                    isAnalyzePaletteOpen = false
                    isManagementPaletteOpen = false
                    isAddMenuOpen = true
                    isAddDragSelecting = true
                    dragSelectedAddKind = addKind(at: drag.location)
                }
                .onEnded { drag in
                    guard isAddDragSelecting else {
                        resetAddDragSelection()
                        return
                    }

                    if let selectedKind = addKind(at: drag.location) {
                        openQuickAdd(kind: selectedKind)
                    } else {
                        isAddMenuOpen = true
                    }

                    resetAddDragSelection()
                }
        )
    }

    private func navButton(
        title: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(isSelected ? AppPalette.teal : Color.secondary)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private var historyButton: some View {
        analyzeFooterLabel
        .frame(maxWidth: .infinity)
        .frame(height: 58)
        .contentShape(Rectangle())
        .gesture(
            TapGesture(count: 2)
                .onEnded {
                    environment.router.openNextAnalyzeScreen()
                    isAnalyzePaletteOpen = false
                    isManagementPaletteOpen = false
                    isAddMenuOpen = false
                }
                .exclusively(
                    before: TapGesture()
                        .onEnded {
                            environment.router.openLastAnalyzeScreen()
                            environment.setHomeMainMenuPresented(false)
                            isAnalyzePaletteOpen = false
                            isManagementPaletteOpen = false
                            isAddMenuOpen = false
                        }
                )
        )
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.42)
                .onEnded { _ in
                    isManagementPaletteOpen = false
                    isAddMenuOpen = false
                    isAnalyzePaletteOpen = true
                    resetAnalyzeDragSelection()
                }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 22, coordinateSpace: .named("RootTabViewSpace"))
                .onChanged { drag in
                    guard drag.translation.height < -28 else { return }

                    isManagementPaletteOpen = false
                    isAddMenuOpen = false
                    isAnalyzePaletteOpen = true
                    isAnalyzeDragSelecting = true
                    dragSelectedAnalyzeScreen = analyzeTool(at: drag.location)?.screen
                }
                .onEnded { drag in
                    guard isAnalyzeDragSelecting else {
                        resetAnalyzeDragSelection()
                        return
                    }

                    if let selectedTool = analyzeTool(at: drag.location) {
                        environment.router.open(selectedTool.screen)
                        environment.setHomeMainMenuPresented(false)
                        isAnalyzePaletteOpen = false
                        isManagementPaletteOpen = false
                        isAddMenuOpen = false
                    } else {
                        isAnalyzePaletteOpen = true
                    }

                    resetAnalyzeDragSelection()
                }
        )
    }

    private var analyzeFooterLabel: some View {
        let isAnalyzeScreenSelected = environment.router.selectedScreen.isAnalyzeScreen
        let primaryTitle = environment.router.lastAnalyzeScreen == .history
            ? environment.copy.history
            : environment.copy.professionalAnalysis
        let secondaryTitle = environment.router.lastAnalyzeScreen == .history
            ? environment.copy.professionalAnalysis
            : environment.copy.history
        let primaryColor: Color = isAnalyzeScreenSelected ? AppPalette.teal : Color.primary
        let secondaryColor: Color = isAnalyzeScreenSelected ? AppPalette.teal : Color.primary

        return VStack(spacing: 4) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isAnalyzeScreenSelected ? AppPalette.teal : Color.secondary)

            VStack(spacing: 0) {
                Text(primaryTitle)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .foregroundStyle(primaryColor.opacity(0.96))

                Text(secondaryTitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .foregroundStyle(secondaryColor.opacity(0.42))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func resetAnalyzeDragSelection() {
        dragSelectedAnalyzeScreen = nil
        isAnalyzeDragSelecting = false
    }

    private func resetManagementDragSelection() {
        dragSelectedManagementScreen = nil
        isManagementDragSelecting = false
    }

    private func resetAddDragSelection() {
        dragSelectedAddKind = nil
        isAddDragSelecting = false
    }

    private func closeFloatingMenus() {
        isAnalyzePaletteOpen = false
        isManagementPaletteOpen = false
        isAddMenuOpen = false
        resetAnalyzeDragSelection()
        resetManagementDragSelection()
        resetAddDragSelection()
    }

    private func prepareForSceneTransitionAwayFromActive() {
        if sceneInactiveDate == nil {
            sceneInactiveDate = Date()
        }
        environment.router.resetLastAnalyzeScreenToHistory()
        closeFloatingMenus()
    }

    private func restoreAfterSceneActivationIfNeeded() {
        let inactiveDuration = sceneInactiveDate.map { Date().timeIntervalSince($0) } ?? 0
        sceneInactiveDate = nil

        guard inactiveDuration > 10 else { return }

        environment.setHomeMainMenuPresented(false)
        closeFloatingMenus()
        environment.router.triggerPrimaryAction()
    }

    private func openQuickAdd(kind: QuickTransactionKind) {
        environment.setHomeMainMenuPresented(false)
        environment.router.triggerPrimaryAction(kind: kind)
        closeFloatingMenus()
    }

    private func addKind(at point: CGPoint) -> QuickTransactionKind? {
        QuickTransactionKind.allCases.first { kind in
            addMenuItemFrames[kind]?.contains(point) == true
        }
    }

    private func managementTool(at point: CGPoint) -> AnalyzeTool? {
        managementTools.first { tool in
            managementToolFrames[tool.screen]?.contains(point) == true
        }
    }

    private func analyzeTool(at point: CGPoint) -> AnalyzeTool? {
        analyzeTools.first { tool in
            analyzeToolFrames[tool.screen]?.contains(point) == true
        }
    }

    private func navButtonLabel(
        title: String,
        systemImage: String,
        isSelected: Bool
    ) -> some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .foregroundStyle(isSelected ? AppPalette.teal : Color.secondary)
        .frame(maxWidth: .infinity)
    }

    private func navButtonLabel(
        title: String,
        customContent: AnyView,
        isSelected: Bool
    ) -> some View {
        VStack(spacing: 4) {
            customContent
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .foregroundStyle(isSelected ? AppPalette.teal : Color.secondary)
        .frame(maxWidth: .infinity)
    }

    private var managementButton: some View {
        Button {
            environment.router.open(.management)
            isAnalyzePaletteOpen = false
            isManagementPaletteOpen = false
            isAddMenuOpen = false
        } label: {
            navButtonLabel(
                title: environment.copy.management,
                systemImage: "slider.horizontal.3",
                isSelected: environment.router.selectedScreen.isManagementScreen
            )
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.42)
                .onEnded { _ in
                    isAnalyzePaletteOpen = false
                    isAddMenuOpen = false
                    isManagementPaletteOpen = true
                    resetManagementDragSelection()
                }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 22, coordinateSpace: .named("RootTabViewSpace"))
                .onChanged { drag in
                    guard drag.translation.height < -28 else { return }

                    isAnalyzePaletteOpen = false
                    isAddMenuOpen = false
                    isManagementPaletteOpen = true
                    isManagementDragSelecting = true
                    dragSelectedManagementScreen = managementTool(at: drag.location)?.screen
                }
                .onEnded { drag in
                    guard isManagementDragSelecting else {
                        resetManagementDragSelection()
                        return
                    }

                    if let selectedTool = managementTool(at: drag.location) {
                        environment.router.open(selectedTool.screen)
                        isManagementPaletteOpen = false
                        isAnalyzePaletteOpen = false
                        isAddMenuOpen = false
                    } else {
                        isManagementPaletteOpen = true
                    }

                    resetManagementDragSelection()
                }
        )
    }

    private var chartsButton: some View {
        Button {
            environment.router.open(.charts)
            isAnalyzePaletteOpen = false
            isManagementPaletteOpen = false
            isAddMenuOpen = false
        } label: {
            navButtonLabel(
                title: environment.copy.charts,
                systemImage: "chart.xyaxis.line",
                isSelected: environment.router.selectedScreen == .charts
            )
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var accountButton: some View {
        Button {
            environment.router.open(.settings)
            environment.setHomeMainMenuPresented(false)
            isAnalyzePaletteOpen = false
            isManagementPaletteOpen = false
            isAddMenuOpen = false
        } label: {
            navButtonLabel(
                title: environment.copy.account,
                systemImage: "person.crop.circle",
                isSelected: environment.router.selectedScreen == .settings
            )
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var dismissBackdrop: some View {
        Color.black.opacity(0.001)
            .contentShape(Rectangle())
            .onTapGesture {
                closeFloatingMenus()
            }
    }

    private var managementPalette: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(environment.copy.management)
                    .font(.footnote.weight(.black))
                    .foregroundStyle(Color.primary.opacity(0.72))

                Text(environment.copy.holdAndDrag)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(Color.white.opacity(0.58)))
            }
            .padding(.horizontal, 6)
            .fixedSize(horizontal: true, vertical: true)

            VStack(spacing: 10) {
                ForEach(managementTools) { tool in
                    Button {
                        environment.router.open(tool.screen)
                        isManagementPaletteOpen = false
                        resetManagementDragSelection()
                    } label: {
                        managementPaletteButtonLabel(for: tool)
                            .background(
                                GeometryReader { proxy in
                                    Color.clear.preference(
                                        key: ManagementToolFramePreferenceKey.self,
                                        value: [tool.screen: proxy.frame(in: .named("RootTabViewSpace"))]
                                    )
                                }
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.54), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 24, y: 14)
        .fixedSize(horizontal: true, vertical: true)
    }

    private var analyzePalette: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(environment.copy.history)
                    .font(.footnote.weight(.black))
                    .foregroundStyle(Color.primary.opacity(0.72))

                Text(environment.copy.holdAndDrag)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(Color.white.opacity(0.58)))
            }
            .padding(.horizontal, 6)
            .fixedSize(horizontal: true, vertical: true)

            VStack(spacing: 10) {
                ForEach(analyzeTools) { tool in
                    Button {
                        environment.router.open(tool.screen)
                        isAnalyzePaletteOpen = false
                        resetAnalyzeDragSelection()
                    } label: {
                        analyzePaletteButtonLabel(for: tool)
                            .background(
                                GeometryReader { proxy in
                                    Color.clear.preference(
                                        key: AnalyzeToolFramePreferenceKey.self,
                                        value: [tool.screen: proxy.frame(in: .named("RootTabViewSpace"))]
                                    )
                                }
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.54), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 24, y: 14)
        .fixedSize(horizontal: true, vertical: true)
    }

    private func analyzePaletteButtonLabel(for tool: AnalyzeTool) -> some View {
        let isDragSelected = tool.screen == dragSelectedAnalyzeScreen
        let isLastSelected = tool.screen == environment.router.lastAnalyzeScreen

        return HStack(spacing: 10) {
            Image(systemName: tool.systemImage)
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tool.tint.gradient))

            Text(analyzeToolTitle(for: tool.screen))
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(isLastSelected ? tool.tint : Color.primary.opacity(0.82))
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .frame(minWidth: 184, alignment: .leading)
        .frame(height: 58)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isDragSelected ? tool.tint.opacity(0.18) : Color.white.opacity(0.82))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isDragSelected || isLastSelected ? tool.tint.opacity(0.55) : Color.white.opacity(0.36), lineWidth: 1)
        )
        .shadow(color: tool.tint.opacity(isDragSelected ? 0.22 : 0.08), radius: isDragSelected ? 14 : 8, y: 7)
        .scaleEffect(isDragSelected ? 1.035 : 1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func analyzeToolTitle(for screen: AppScreen) -> String {
        switch screen {
        case .history:
            return environment.copy.history
        case .overview:
            return environment.copy.professionalAnalysis
        case .home, .proAnalysis, .management, .analytics, .cashFlow, .categories, .charts, .wallets, .budgets, .character, .settings:
            return ""
        }
    }

    private func managementPaletteButtonLabel(for tool: AnalyzeTool) -> some View {
        let isDragSelected = tool.screen == dragSelectedManagementScreen
        let isLastSelected = tool.screen == environment.router.lastManagementScreen

        return HStack(spacing: 10) {
            Image(systemName: tool.systemImage)
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tool.tint.gradient))

            Text(managementToolTitle(for: tool.screen))
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(isLastSelected ? tool.tint : Color.primary.opacity(0.82))
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .frame(minWidth: 184, alignment: .leading)
        .frame(height: 58)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isDragSelected ? tool.tint.opacity(0.18) : Color.white.opacity(0.82))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isDragSelected || isLastSelected ? tool.tint.opacity(0.55) : Color.white.opacity(0.36), lineWidth: 1)
        )
        .shadow(color: tool.tint.opacity(isDragSelected ? 0.22 : 0.08), radius: isDragSelected ? 14 : 8, y: 7)
        .scaleEffect(isDragSelected ? 1.035 : 1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func managementToolTitle(for screen: AppScreen) -> String {
        switch screen {
        case .management:
            return environment.copy.management
        case .analytics:
            return environment.copy.analytics
        case .categories:
            return environment.copy.categories
        case .wallets:
            return environment.copy.wallets
        case .budgets:
            return environment.copy.budgets
        case .settings:
            return environment.copy.settings
        case .home, .history, .overview, .proAnalysis, .cashFlow, .charts, .character:
            return ""
        }
    }

    private var managementCarousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(managementCarouselTabs) { tool in
                    Button {
                        environment.router.open(tool.screen)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tool.systemImage)
                                .font(.system(size: 13, weight: .black))

                            Text(managementToolTitle(for: tool.screen))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(environment.router.selectedScreen == tool.screen ? .white : Color.primary.opacity(0.74))
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(
                            Capsule(style: .continuous)
                                .fill(
                                    environment.router.selectedScreen == tool.screen
                                    ? AnyShapeStyle(tool.tint.gradient)
                                    : AnyShapeStyle(Color.white.opacity(0.70))
                                )
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(
                                    environment.router.selectedScreen == tool.screen
                                    ? tool.tint.opacity(0.18)
                                    : Color.white.opacity(0.64),
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(Color.white.opacity(0.58), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 16, y: 8)
    }

    private var addKindMenu: some View {
        ViewThatFits(in: .horizontal) {
            addKindMenuContent
                .frame(maxWidth: 360)

            addKindMenuContent
        }
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var addKindMenuContent: some View {
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                addKindButton(kind: .income, title: environment.copy.income, systemImage: "arrow.down.left", tint: AppPalette.green)
                addKindButton(kind: .expense, title: environment.copy.expense, systemImage: "arrow.up.right", tint: AppPalette.red)
            }
        }
        .padding(14)
        .frame(height: 154)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 46, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppPalette.green.opacity(0.26),
                                AppPalette.teal.opacity(0.16),
                                AppPalette.red.opacity(0.26)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .blur(radius: 18)
                    .padding(.horizontal, -10)
                    .padding(.vertical, -18)

                RoundedRectangle(cornerRadius: 42, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 42, style: .continuous)
                            .stroke(Color.white.opacity(0.46), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.12), radius: 26, y: 14)
            }
        )
    }

    private func addKindButton(
        kind: QuickTransactionKind,
        title: String,
        systemImage: String,
        tint: Color
    ) -> some View {
        let isSelected = dragSelectedAddKind == kind

        return Button {
            openQuickAdd(kind: kind)
            resetAddDragSelection()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .black))

                Text(title)
                    .font(.title2.weight(.black))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: isSelected ? 132 : 124)
            .contentShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                tint.opacity(isSelected ? 1.0 : 0.90),
                                tint.opacity(isSelected ? 0.82 : 0.74)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(alignment: .topLeading) {
                Circle()
                    .fill(Color.white.opacity(isSelected ? 0.22 : 0.16))
                    .frame(width: 74, height: 74)
                    .blur(radius: 18)
                    .offset(x: -16, y: -22)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .stroke(Color.white.opacity(isSelected ? 0.72 : 0.38), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: tint.opacity(isSelected ? 0.30 : 0.12), radius: isSelected ? 20 : 12, y: 10)
            .scaleEffect(isSelected ? 1.04 : 1)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: AddMenuItemFramePreferenceKey.self,
                        value: [kind: proxy.frame(in: .named("RootTabViewSpace"))]
                    )
                }
            )
        }
        .buttonStyle(.plain)
    }

}

private final class RootScreenModels: ObservableObject {
    private var homeViewModel: HomeViewModel?
    private var historyViewModel: HistoryViewModel?
    private var settingsViewModel: SettingsViewModel?

    func home(container: DependencyContainer) -> HomeViewModel {
        if let homeViewModel {
            return homeViewModel
        }

        let homeViewModel = HomeViewModel(container: container)
        self.homeViewModel = homeViewModel
        return homeViewModel
    }

    func history(container: DependencyContainer) -> HistoryViewModel {
        if let historyViewModel {
            return historyViewModel
        }

        let historyViewModel = HistoryViewModel(container: container)
        self.historyViewModel = historyViewModel
        return historyViewModel
    }

    func settings(container: DependencyContainer, currentLanguage: AppLanguage) -> SettingsViewModel {
        if let settingsViewModel {
            return settingsViewModel
        }

        let settingsViewModel = SettingsViewModel(
            container: container,
            currentLanguage: currentLanguage
        )
        self.settingsViewModel = settingsViewModel
        return settingsViewModel
    }
}

private struct AddMenuItemFramePreferenceKey: PreferenceKey {
    static let defaultValue: [QuickTransactionKind: CGRect] = [:]

    static func reduce(value: inout [QuickTransactionKind: CGRect], nextValue: () -> [QuickTransactionKind: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct ManagementToolFramePreferenceKey: PreferenceKey {
    static let defaultValue: [AppScreen: CGRect] = [:]

    static func reduce(value: inout [AppScreen: CGRect], nextValue: () -> [AppScreen: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct AnalyzeToolFramePreferenceKey: PreferenceKey {
    static let defaultValue: [AppScreen: CGRect] = [:]

    static func reduce(value: inout [AppScreen: CGRect], nextValue: () -> [AppScreen: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct AnalyzeTool: Identifiable {
    let screen: AppScreen
    let systemImage: String
    let tint: Color

    var id: AppScreen { screen }
}

private struct AnalyzePlaceholderView: View {
    let headerScreen: AppScreen?
    let title: String
    let subtitle: String
    let systemImage: String

    init(headerScreen: AppScreen? = nil, title: String, subtitle: String, systemImage: String) {
        self.headerScreen = headerScreen
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
    }

    var body: some View {
        GeometryReader { proxy in
            let topPadding = AnalyzeScreenLayout.topPadding(for: proxy.safeAreaInsets.top)
            let bottomPadding = max(proxy.safeAreaInsets.bottom + 132, 156)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 26) {
                    if let headerScreen {
                        AnalyzeTopHeader(currentScreen: headerScreen)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(spacing: 18) {
                        Image(systemName: systemImage)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(AppPalette.teal)
                            .frame(width: 72, height: 72)
                            .background(Circle().fill(AppPalette.teal.opacity(0.10)))

                        VStack(spacing: 8) {
                            Text(title)
                                .font(.largeTitle.weight(.bold))

                            Text(subtitle)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 280)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: max(proxy.size.height * 0.54, 320))
                }
                .padding(.horizontal, AnalyzeScreenLayout.horizontalPadding)
                .padding(.top, topPadding)
                .padding(.bottom, bottomPadding)
                .frame(maxWidth: .infinity)
            }
            .background(Color.clear)
        }
    }
}

private struct ProAnalysisView: View {
    let copy: AppCopy
    let transactions: [Transaction]
    let categories: [Category]

    private var snapshot: ProAnalysisSnapshot {
        ProAnalysisSnapshot.make(transactions: transactions, categories: categories, copy: copy, now: Date())
    }

    var body: some View {
        GeometryReader { proxy in
            let topPadding = AnalyzeScreenLayout.topPadding(for: proxy.safeAreaInsets.top)
            let bottomPadding = max(proxy.safeAreaInsets.bottom + 144, 176)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: AnalyzeScreenLayout.menuBottomSpacing) {
                    AnalyzeTopHeader(currentScreen: .proAnalysis)

                    VStack(spacing: 10) {
                        cashFlowCard
                        categoriesCard
                        timelineCard
                        comparisonCard
                        behaviorCard
                    }
                }
                .padding(.horizontal, AnalyzeScreenLayout.horizontalPadding)
                .padding(.top, topPadding)
                .padding(.bottom, bottomPadding)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(Color.clear)
        }
    }

    private var cashFlowCard: some View {
        ProAnalysisCard(
            title: copy.proCashFlowTitle,
            subtitle: copy.proCashFlowSubtitle,
            accent: AppPalette.teal,
            gradient: LinearGradient(
                colors: [Color.white.opacity(0.88), AppPalette.teal.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ProAnalysisMiniMetric(label: copy.income, value: snapshot.incomeText)
                    ProAnalysisMiniMetric(label: copy.expense, value: snapshot.expenseText)
                }

                Text(snapshot.balancePeriodText)
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundStyle(snapshot.balanceColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)

                Text(snapshot.balanceDirectionText)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .lineLimit(1)

                HStack {
                    Text(copy.proTrendTitle)
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.56))

                    Spacer(minLength: 8)

                    Text(snapshot.chartRangeText)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.42))
                }
            }
        }
    }

    private var categoriesCard: some View {
        ProAnalysisCard(
            title: copy.proCategoriesTitle,
            subtitle: copy.proCategoriesSubtitle,
            accent: AppPalette.orange,
            gradient: LinearGradient(
                colors: [Color.white.opacity(0.88), AppPalette.orange.opacity(0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(snapshot.topCategories.enumerated()), id: \.offset) { index, category in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(category.color)
                                    .frame(width: 8, height: 8)

                                Text(category.name)
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                                    .foregroundStyle(Color.primary.opacity(0.94))

                                Spacer(minLength: 8)

                                Text(category.amountText)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color.primary.opacity(0.48))

                                Text(category.shareText)
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(index == 0 ? AppPalette.orange : Color.primary.opacity(0.7))
                            }

                            ProgressView(value: category.share, total: 1)
                                .tint(category.color)
                        }
                    }
                }

                Text(snapshot.categoryInsightText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.62))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var timelineCard: some View {
        ProAnalysisCard(
            title: copy.proTimelineTitle,
            subtitle: copy.proTimelineSubtitle,
            accent: AppPalette.purple,
            gradient: LinearGradient(
                colors: [Color.white.opacity(0.88), AppPalette.purple.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .lastTextBaseline) {
                    Text(snapshot.peakDayAmountText)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(AppPalette.red)

                    Text(snapshot.peakDayLabelText)
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(Color.primary.opacity(0.54))
                }

                Chart(snapshot.timelineSeries, id: \.shortLabel) { item in
                    BarMark(
                        x: .value("Day", item.shortLabel),
                        y: .value("Expense", item.value)
                    )
                    .foregroundStyle(item.isPeak ? AnyShapeStyle(AppPalette.purpleGradient) : AnyShapeStyle(AppPalette.purple.opacity(0.45)))
                    .cornerRadius(6)
                }
                .chartLegend(.hidden)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel()
                            .font(.system(size: 9, weight: .black, design: .rounded))
                    }
                }
                .chartPlotStyle { plot in
                    plot
                        .background(Color.white.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .frame(height: 96)

                Text(snapshot.timelineInsightText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.58))
            }
        }
    }

    private var comparisonCard: some View {
        ProAnalysisCard(
            title: copy.proComparisonTitle,
            subtitle: copy.proComparisonSubtitle,
            accent: snapshot.comparisonColor,
            gradient: LinearGradient(
                colors: [Color.white.opacity(0.88), snapshot.comparisonColor.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(snapshot.comparisonDirectionText)
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.96))

                        Text(snapshot.comparisonPercentText)
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .foregroundStyle(snapshot.comparisonColor)
                    }

                    Spacer(minLength: 12)

                    Image(systemName: snapshot.comparisonSystemImage)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(snapshot.comparisonColor)
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(snapshot.comparisonColor.opacity(0.12)))
                }

                HStack(spacing: 10) {
                    ProAnalysisMiniMetric(label: copy.proCurrentPeriodTitle, value: snapshot.currentPeriodExpenseText)
                    ProAnalysisMiniMetric(label: copy.proPreviousPeriodTitle, value: snapshot.previousPeriodExpenseText)
                }

                Text(snapshot.comparisonInsightText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.58))
            }
        }
    }

    private var behaviorCard: some View {
        ProAnalysisCard(
            title: copy.proBehaviorTitle,
            subtitle: copy.proBehaviorSubtitle,
            accent: AppPalette.green,
            gradient: LinearGradient(
                colors: [Color.white.opacity(0.88), AppPalette.green.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ProAnalysisMiniMetric(label: copy.proTransactionsTitle, value: snapshot.transactionCountText)
                    ProAnalysisMiniMetric(label: copy.proActiveDaysTitle, value: snapshot.activeDaysText)
                }

                HStack(spacing: 10) {
                    ProAnalysisMiniMetric(label: copy.proFrequencyTitle, value: snapshot.frequencyText)
                    ProAnalysisMiniMetric(label: copy.proControlTitle, value: snapshot.behaviorStateText)
                }

                Text(snapshot.behaviorInsightText)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.88))

                Text(snapshot.behaviorDetailText)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.54))
            }
        }
    }
}

private struct ProAnalysisCard<Content: View>: View {
    let title: String
    let subtitle: String
    let accent: Color
    let gradient: LinearGradient
    let content: Content

    init(
        title: String,
        subtitle: String,
        accent: Color,
        gradient: LinearGradient,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.accent = accent
        self.gradient = gradient
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(accent)
                    .textCase(.uppercase)

                Text(subtitle)
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.96))
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
            }

            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 228, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(gradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(Color.white.opacity(0.72), lineWidth: 1)
        )
        .shadow(color: accent.opacity(0.12), radius: 24, y: 12)
    }
}

private struct ProAnalysisPill: View {
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.36))

            Text(value)
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(tint.opacity(0.10)))
    }
}

private struct ProAnalysisMiniMetric: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.34))

            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.42))
        )
    }
}

private struct ProAnalysisSnapshot {
    struct BarPoint {
        let shortLabel: String
        let value: Int
        let height: CGFloat
        let isPeak: Bool
    }

    struct CategorySlice {
        let name: String
        let amountText: String
        let share: Double
        let shareText: String
        let color: Color
    }

    let incomeText: String
    let expenseText: String
    let balanceText: String
    let balancePeriodText: String
    let balanceDirectionText: String
    let balanceColor: Color
    let chartRangeText: String
    let netSeries: [BarPoint]
    let topCategories: [CategorySlice]
    let categoryInsightText: String
    let timelineSeries: [BarPoint]
    let peakDayAmountText: String
    let peakDayLabelText: String
    let timelineInsightText: String
    let comparisonDirectionText: String
    let comparisonPercentText: String
    let comparisonColor: Color
    let comparisonSystemImage: String
    let currentPeriodExpenseText: String
    let previousPeriodExpenseText: String
    let comparisonInsightText: String
    let transactionCountText: String
    let activeDaysText: String
    let frequencyText: String
    let behaviorStateText: String
    let behaviorInsightText: String
    let behaviorDetailText: String

    static func make(transactions: [Transaction], categories: [Category], copy: AppCopy, now: Date) -> ProAnalysisSnapshot {
        let calendar = Calendar.current
        let activeTransactions = transactions.filter { $0.deletedAt == nil }
        let currency = activeTransactions.first?.currency ?? "USD"
        let today = calendar.startOfDay(for: now)
        let sevenDaysStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let thirtyDaysStart = calendar.date(byAdding: .day, value: -29, to: today) ?? today
        let previousThirtyStart = calendar.date(byAdding: .day, value: -59, to: today) ?? today

        let currentThirty = activeTransactions.filter { $0.occurredAt >= thirtyDaysStart }
        let previousThirty = activeTransactions.filter { $0.occurredAt >= previousThirtyStart && $0.occurredAt < thirtyDaysStart }
        let currentExpenses = currentThirty.filter { $0.type == .expense }
        let currentIncome = currentThirty.filter { $0.type == .income }
        let expenseTotal = currentExpenses.reduce(0) { $0 + $1.amountMinorUnits }
        let incomeTotal = currentIncome.reduce(0) { $0 + $1.amountMinorUnits }
        let balance = incomeTotal - expenseTotal

        let dayStarts = (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: sevenDaysStart)
        }

        let netSeries = dayStarts.map { day -> BarPoint in
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let dayTransactions = activeTransactions.filter { $0.occurredAt >= day && $0.occurredAt < nextDay }
            let income = dayTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amountMinorUnits }
            let expense = dayTransactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amountMinorUnits }
            return BarPoint(shortLabel: shortWeekday(day, language: copy.appLanguage), value: income - expense, height: 0, isPeak: false)
        }
        .normalizedBars(minHeight: 22, maxHeight: 82, keyPath: \.value)

        let categoryMap = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let topCategorySlices = currentExpenses
            .reduce(into: [UUID: Int]()) { partial, transaction in
                partial[transaction.categoryID, default: 0] += transaction.amountMinorUnits
            }
            .sorted { $0.value > $1.value }
            .prefix(3)
            .enumerated()
            .map { index, entry in
                let category = categoryMap[entry.key]
                let share = expenseTotal > 0 ? Double(entry.value) / Double(expenseTotal) : 0
                return CategorySlice(
                    name: copy.localizedCategoryName(category?.name ?? fallbackCategoryName(copy.appLanguage, index: index)),
                    amountText: CurrencyFormatter.string(for: entry.value, currencyCode: currency),
                    share: share,
                    shareText: percentText(share),
                    color: categoryColor(index: index)
                )
            }

        let paddedTopCategories = topCategorySlices.isEmpty
            ? [CategorySlice(name: fallbackCategoryName(copy.appLanguage, index: 0), amountText: CurrencyFormatter.string(for: 0, currencyCode: currency), share: 1, shareText: "0%", color: categoryColor(index: 0))]
            : topCategorySlices

        let timelineBars = dayStarts.map { day -> BarPoint in
            let nextDay = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let expense = activeTransactions
                .filter { $0.type == .expense && $0.occurredAt >= day && $0.occurredAt < nextDay }
                .reduce(0) { $0 + $1.amountMinorUnits }
            return BarPoint(shortLabel: shortWeekday(day, language: copy.appLanguage), value: expense, height: 0, isPeak: false)
        }

        let peakExpense = timelineBars.map(\.value).max() ?? 0
        let timelineSeries = timelineBars
            .map { item in
                BarPoint(shortLabel: item.shortLabel, value: item.value, height: 0, isPeak: item.value == peakExpense && peakExpense > 0)
            }
            .normalizedBars(minHeight: 18, maxHeight: 86, keyPath: \.value)

        let peakIndex = timelineBars.firstIndex(where: { $0.value == peakExpense }) ?? 0
        let peakDay = dayStarts.indices.contains(peakIndex) ? dayStarts[peakIndex] : today
        let previousExpenseTotal = previousThirty.filter { $0.type == .expense }.reduce(0) { $0 + $1.amountMinorUnits }
        let comparisonDelta = expenseTotal - previousExpenseTotal
        let comparisonShare: Double
        if previousExpenseTotal > 0 {
            comparisonShare = Double(comparisonDelta) / Double(previousExpenseTotal)
        } else {
            comparisonShare = expenseTotal > 0 ? 1 : 0
        }

        let activeDays = Set(currentThirty.map { calendar.startOfDay(for: $0.occurredAt) }).count
        let transactionCount = currentThirty.count
        let frequency = activeDays > 0 ? Double(transactionCount) / Double(activeDays) : 0

        return ProAnalysisSnapshot(
            incomeText: CurrencyFormatter.string(for: incomeTotal, currencyCode: currency),
            expenseText: CurrencyFormatter.string(for: expenseTotal, currencyCode: currency),
            balanceText: signedAmountText(balance, currency: currency),
            balancePeriodText: balancePeriodText(balance, currency: currency, language: copy.appLanguage),
            balanceDirectionText: balanceDirection(balance, language: copy.appLanguage),
            balanceColor: balance >= 0 ? AppPalette.teal : AppPalette.red,
            chartRangeText: rangeLabel(from: sevenDaysStart, to: today, language: copy.appLanguage),
            netSeries: netSeries,
            topCategories: paddedTopCategories,
            categoryInsightText: topCategoryInsight(from: paddedTopCategories.first?.name, language: copy.appLanguage),
            timelineSeries: timelineSeries,
            peakDayAmountText: CurrencyFormatter.string(for: peakExpense, currencyCode: currency),
            peakDayLabelText: peakDayText(date: peakDay, language: copy.appLanguage),
            timelineInsightText: timelineInsight(amount: peakExpense, date: peakDay, language: copy.appLanguage),
            comparisonDirectionText: comparisonDirection(comparisonDelta, language: copy.appLanguage),
            comparisonPercentText: signedPercentText(comparisonShare),
            comparisonColor: comparisonDelta <= 0 ? AppPalette.green : AppPalette.red,
            comparisonSystemImage: comparisonDelta <= 0 ? "arrow.down.left" : "arrow.up.right",
            currentPeriodExpenseText: CurrencyFormatter.string(for: expenseTotal, currencyCode: currency),
            previousPeriodExpenseText: CurrencyFormatter.string(for: previousExpenseTotal, currencyCode: currency),
            comparisonInsightText: comparisonInsight(delta: comparisonDelta, share: comparisonShare, language: copy.appLanguage),
            transactionCountText: "\(transactionCount)",
            activeDaysText: "\(activeDays)",
            frequencyText: String(format: "%.1fx", frequency),
            behaviorStateText: behaviorLabel(for: frequency, language: copy.appLanguage),
            behaviorInsightText: behaviorHeadline(for: frequency, language: copy.appLanguage),
            behaviorDetailText: behaviorDetail(transactionCount: transactionCount, activeDays: activeDays, language: copy.appLanguage)
        )
    }

    private static func shortWeekday(_ date: Date, language: AppLanguage) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(for: language)
        formatter.dateFormat = "EE"
        return formatter.string(from: date).uppercased()
    }

    private static func rangeLabel(from start: Date, to end: Date, language: AppLanguage) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(for: language)
        formatter.dateFormat = "d MMM"
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    private static func peakDayText(date: Date, language: AppLanguage) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(for: language)
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }

    private static func timelineInsight(amount: Int, date: Date, language: AppLanguage) -> String {
        let weekday = peakDayText(date: date, language: language)
        return amount > 0
            ? AppLocalizer.formatted("pro.timeline_insight_peak", language: language, fallback: "Your strongest spike hit on %@", weekday)
            : AppLocalizer.localized("pro.timeline_insight_flat", language: language, fallback: "No sharp spending spikes lately")
    }

    private static func topCategoryInsight(from name: String?, language: AppLanguage) -> String {
        let categoryName = name ?? fallbackCategoryName(language, index: 0)
        return AppLocalizer.formatted("pro.top_category_insight", language: language, fallback: "%@ is eating the biggest slice of your budget", categoryName)
    }

    private static func balanceDirection(_ balance: Int, language: AppLanguage) -> String {
        return AppLocalizer.localized(
            balance >= 0 ? "pro.balance_direction_positive" : "pro.balance_direction_negative",
            language: language,
            fallback: balance >= 0 ? "You're above zero" : "You're below zero"
        )
    }

    private static func balancePeriodText(_ balance: Int, currency: String, language: AppLanguage) -> String {
        let amount = signedAmountText(balance, currency: currency)
        return AppLocalizer.formatted("pro.balance_period", language: language, fallback: "%@ this month", amount)
    }

    private static func comparisonDirection(_ delta: Int, language: AppLanguage) -> String {
        return AppLocalizer.localized(
            delta <= 0 ? "pro.comparison_direction_better" : "pro.comparison_direction_worse",
            language: language,
            fallback: delta <= 0 ? "You're doing better" : "You're doing worse"
        )
    }

    private static func comparisonInsight(delta: Int, share: Double, language: AppLanguage) -> String {
        let percent = signedPercentText(share)
        return AppLocalizer.formatted(
            delta <= 0 ? "pro.comparison_insight_down" : "pro.comparison_insight_up",
            language: language,
            fallback: delta <= 0 ? "Spending is down %@ versus last period" : "Spending is up %@ versus last period",
            percent
        )
    }

    private static func behaviorHeadline(for frequency: Double, language: AppLanguage) -> String {
        if frequency >= 2.2 {
            return AppLocalizer.localized("pro.behavior_headline_chaotic", language: language, fallback: "This still looks chaotic")
        }
        if frequency >= 1.4 {
            return AppLocalizer.localized("pro.behavior_headline_hot", language: language, fallback: "You have control, but the pace is hot")
        }
        return AppLocalizer.localized("pro.behavior_headline_controlled", language: language, fallback: "Your rhythm looks under control")
    }

    private static func behaviorDetail(transactionCount: Int, activeDays: Int, language: AppLanguage) -> String {
        return AppLocalizer.formatted("pro.behavior_detail", language: language, fallback: "%d transactions across %d active days", transactionCount, activeDays)
    }

    private static func behaviorLabel(for frequency: Double, language: AppLanguage) -> String {
        if frequency >= 2.2 {
            return AppLocalizer.localized("pro.behavior_label_chaotic", language: language, fallback: "Chaotic")
        }
        if frequency >= 1.4 {
            return AppLocalizer.localized("pro.behavior_label_heated", language: language, fallback: "Heated")
        }
        return AppLocalizer.localized("pro.behavior_label_controlled", language: language, fallback: "Controlled")
    }

    private static func signedAmountText(_ amountMinorUnits: Int, currency: String) -> String {
        let absolute = CurrencyFormatter.string(for: abs(amountMinorUnits), currencyCode: currency)
        return "\(amountMinorUnits >= 0 ? "+" : "-")\(absolute)"
    }

    private static func signedPercentText(_ share: Double) -> String {
        let value = Int((abs(share) * 100).rounded())
        return "\(share >= 0 ? "+" : "-")\(value)%"
    }

    private static func percentText(_ share: Double) -> String {
        "\(Int((share * 100).rounded()))%"
    }

    private static func fallbackCategoryName(_ language: AppLanguage, index: Int) -> String {
        let names = AppLocalizer.localized("pro.fallback_category_names", language: language, fallback: "Category|Spending|Other")
            .components(separatedBy: "|")
        return names[min(index, names.count - 1)]
    }

    private static func categoryColor(index: Int) -> Color {
        switch index {
        case 0: return AppPalette.orange
        case 1: return AppPalette.teal
        default: return AppPalette.purple
        }
    }

    private static func locale(for language: AppLanguage) -> Locale {
        Locale(identifier: language.localeIdentifier)
    }
}

private extension Array where Element == ProAnalysisSnapshot.BarPoint {
    func normalizedBars(
        minHeight: CGFloat,
        maxHeight: CGFloat,
        keyPath: KeyPath<ProAnalysisSnapshot.BarPoint, Int>
    ) -> [ProAnalysisSnapshot.BarPoint] {
        let maxValue = self.map { abs($0[keyPath: keyPath]) }.max() ?? 0
        guard maxValue > 0 else {
            return map { item in
                ProAnalysisSnapshot.BarPoint(
                    shortLabel: item.shortLabel,
                    value: item.value,
                    height: minHeight,
                    isPeak: item.isPeak
                )
            }
        }

        return map { item in
            let ratio = CGFloat(abs(item[keyPath: keyPath])) / CGFloat(maxValue)
            let height = minHeight + ((maxHeight - minHeight) * ratio)
            return ProAnalysisSnapshot.BarPoint(
                shortLabel: item.shortLabel,
                value: item.value,
                height: height,
                isPeak: item.isPeak
            )
        }
    }
}

struct AnalyzeTopHeader: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.colorScheme) private var colorScheme

    let currentScreen: AppScreen

    private var screens: [AppScreen] {
        AppScreen.analyzeScreens
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GeometryReader { proxy in
                let segmentWidth = proxy.size.width / CGFloat(max(screens.count, 1))

                HStack(spacing: 0) {
                    ForEach(Array(screens.enumerated()), id: \.element) { index, screen in
                        Button {
                            guard environment.router.selectedScreen != screen else { return }
                            environment.router.open(screen)
                        } label: {
                            let isSelected = environment.router.selectedScreen == screen
                            let tint = tint(for: screen)

                            Text(title(for: screen))
                                .font(.system(size: 17, weight: .black, design: .rounded))
                                .foregroundStyle(isSelected ? Color.white : tint)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                                .padding(.horizontal, 16)
                                .frame(height: 38)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(tint.opacity(isSelected ? 0.96 : 0.16))
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(tint.opacity(isSelected ? 0 : 0.18), lineWidth: 1)
                                )
                                .shadow(color: tint.opacity(isSelected ? 0.22 : 0), radius: 10, y: 5)
                                .frame(maxWidth: .infinity, alignment: alignment(for: index))
                        }
                        .buttonStyle(.plain)
                        .frame(width: segmentWidth)
                    }
                }
            }
            .frame(height: 38)
            .padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: analyzeHeaderBackgroundColor, location: 0),
                    .init(color: analyzeHeaderBackgroundColor, location: 0.52),
                    .init(color: analyzeHeaderBackgroundColor.opacity(0.92), location: 0.66),
                    .init(color: analyzeHeaderBackgroundColor.opacity(0.56), location: 0.82),
                    .init(color: analyzeHeaderBackgroundColor.opacity(0.16), location: 0.94),
                    .init(color: analyzeHeaderBackgroundColor.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 172)
            .padding(.horizontal, -AnalyzeScreenLayout.horizontalPadding)
            .padding(.top, -AnalyzeScreenLayout.headerBackdropTopExtension)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        }
    }

    private var analyzeHeaderBackgroundColor: Color {
        colorScheme == .dark ? Color(red: 0.12, green: 0.13, blue: 0.16) : Color.white
    }

    private func title(for screen: AppScreen) -> String {
        switch screen {
        case .overview:
            return environment.copy.professionalAnalysis
        case .history:
            return environment.copy.history
        case .home, .management, .analytics, .cashFlow, .categories, .charts, .wallets, .budgets, .character, .settings, .proAnalysis:
            return ""
        }
    }

    private func tint(for screen: AppScreen) -> Color {
        switch screen {
        case .overview:
            return AppPalette.red
        case .history:
            return AppPalette.teal
        case .home, .management, .analytics, .cashFlow, .categories, .charts, .wallets, .budgets, .character, .settings, .proAnalysis:
            return AppPalette.teal
        }
    }

    private func alignment(for index: Int) -> Alignment {
        switch (index, screens.count) {
        case (0, _):
            return .leading
        case (_, 2):
            return .trailing
        case (1, _):
            return .center
        default:
            return .trailing
        }
    }

}

enum AnalyzeScreenLayout {
    static let horizontalPadding: CGFloat = 16
    static let menuBottomSpacing: CGFloat = 12
    static let headerBackdropTopExtension: CGFloat = 132

    static func topPadding(for safeAreaTop: CGFloat) -> CGFloat {
        max(safeAreaTop + 14, 74)
    }
}

struct RootTabView_Previews: PreviewProvider {
    static var previews: some View {
        RootTabView()
            .environmentObject(AppEnvironment.bootstrap())
    }
}

private struct OnboardingCurrencyOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }
}

private struct OnboardingTypewriterSegment: Hashable {
    let text: String
    let pauseAfterMilliseconds: UInt64
}

private struct OnboardingTypewriterText: View {
    let text: String
    let animationTrigger: Int
    let font: Font
    let color: Color
    let textAlignment: TextAlignment
    var lineSpacing: CGFloat = 0
    var millisecondsPerCharacter: UInt64 = 42
    var pauseAfterMilliseconds: UInt64 = 0
    var onFinished: (() -> Void)?

    @State private var displayedText = ""

    var body: some View {
        ZStack {
            Text(text)
                .font(font)
                .lineSpacing(lineSpacing)
                .multilineTextAlignment(textAlignment)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()

            Text(displayedText)
                .font(font)
                .foregroundStyle(color)
                .lineSpacing(lineSpacing)
                .multilineTextAlignment(textAlignment)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .task(id: "\(animationTrigger)-\(text)") {
            await animateTyping()
        }
    }

    private func animateTyping() async {
        displayedText = ""

        for character in text {
            guard Task.isCancelled == false else { return }
            displayedText.append(character)
            try? await Task.sleep(for: .milliseconds(millisecondsPerCharacter))
        }

        if pauseAfterMilliseconds > 0 {
            try? await Task.sleep(for: .milliseconds(pauseAfterMilliseconds))
        }

        guard Task.isCancelled == false else { return }
        await MainActor.run {
            onFinished?()
        }
    }
}

private struct OnboardingTimelineTypewriterText: View {
    let segments: [OnboardingTypewriterSegment]
    let animationTrigger: Int
    let font: Font
    let color: Color
    let textAlignment: TextAlignment
    var lineSpacing: CGFloat = 0
    var millisecondsPerCharacter: UInt64 = 72
    var onFinished: (() -> Void)?

    @State private var displayedText = ""

    private var fullText: String {
        segments.map(\.text).joined()
    }

    var body: some View {
        ZStack {
            Text(fullText)
                .font(font)
                .lineSpacing(lineSpacing)
                .multilineTextAlignment(textAlignment)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()

            Text(displayedText)
                .font(font)
                .foregroundStyle(color)
                .lineSpacing(lineSpacing)
                .multilineTextAlignment(textAlignment)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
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
                try? await Task.sleep(for: .milliseconds(millisecondsPerCharacter))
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
}
