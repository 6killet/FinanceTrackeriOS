import Combine
import Foundation
import SwiftUI

enum AppPalette {
    static let backgroundBase = adaptiveColor(
        light: UIColor(red: 0.945, green: 0.961, blue: 0.976, alpha: 1),
        dark: UIColor(red: 0.058, green: 0.074, blue: 0.102, alpha: 1)
    )
    static let backgroundOverlay = adaptiveColor(
        light: UIColor(red: 0.796, green: 0.835, blue: 0.961, alpha: 1),
        dark: UIColor(red: 0.090, green: 0.121, blue: 0.168, alpha: 1)
    )
    static let backgroundBlueSpot = adaptiveColor(
        light: UIColor(red: 0.227, green: 0.525, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.176, green: 0.384, blue: 0.780, alpha: 1)
    )
    static let backgroundPurpleSpot = adaptiveColor(
        light: UIColor(red: 0.482, green: 0.380, blue: 1.0, alpha: 1),
        dark: UIColor(red: 0.302, green: 0.220, blue: 0.620, alpha: 1)
    )

    static let greenStart = Color(red: 0.086, green: 0.639, blue: 0.290)
    static let greenEnd = Color(red: 0.133, green: 0.773, blue: 0.369)
    static let redStart = Color(red: 0.863, green: 0.149, blue: 0.149)
    static let redEnd = Color(red: 0.937, green: 0.267, blue: 0.267)
    static let orangeStart = Color(red: 0.949, green: 0.529, blue: 0.184)
    static let orangeEnd = Color(red: 0.980, green: 0.651, blue: 0.267)
    static let tealStart = Color(red: 0.024, green: 0.714, blue: 0.831)
    static let tealEnd = Color(red: 0.404, green: 0.910, blue: 0.976)
    static let purpleStart = Color(red: 0.545, green: 0.361, blue: 0.965)
    static let purpleEnd = Color(red: 0.655, green: 0.545, blue: 0.980)

    static let softBackgroundTop = backgroundBase
    static let softBackgroundMid = Color(
        red: (0.945 + 0.796) / 2,
        green: (0.961 + 0.835) / 2,
        blue: (0.976 + 0.961) / 2
    )
    static let softBackgroundBottom = backgroundOverlay

    static let green = greenStart
    static let red = redStart
    static let orange = orangeStart
    static let teal = tealStart
    static let purple = purpleStart

    static var orangeGradient: LinearGradient {
        LinearGradient(colors: [orangeStart, orangeEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var greenGradient: LinearGradient {
        LinearGradient(colors: [greenStart, greenEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var redGradient: LinearGradient {
        LinearGradient(colors: [redStart, redEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var tealGradient: LinearGradient {
        LinearGradient(colors: [tealStart, tealEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var purpleGradient: LinearGradient {
        LinearGradient(colors: [purpleStart, purpleEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func adaptiveColor(light: UIColor, dark: UIColor) -> Color {
        Color(
            UIColor { traits in
                traits.userInterfaceStyle == .dark ? dark : light
            }
        )
    }
}

@MainActor
final class AppEnvironment: ObservableObject {
    struct LaunchFailure: Equatable {
        let title: String
        let message: String
    }

    struct NotificationPermissionPrompt: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let message: String
        let actionTitle: String
    }

    enum InitialOnboardingStep: Equatable {
        case welcome
        case manifest
        case currency
        case notifications
        case interfaceIntro
    }

    @Published private(set) var appLanguage: AppLanguage
    @Published private(set) var appThemeMode: AppThemeMode
    @Published private(set) var homeStreakStyle: HomeStreakStyle
    @Published private(set) var adminModeEnabled: Bool
    @Published private(set) var mockDataEnabled: Bool
    @Published private(set) var activeCurrencies: [String]
    @Published private(set) var keepsCategoryPickerExpanded: Bool
    @Published private(set) var accountsEnabled: Bool
    @Published private(set) var quickEntryAutoOpenEnabled: Bool
    @Published private(set) var accounts: [Account]
    @Published private(set) var exchangeRateSnapshot: ExchangeRateSnapshot?
    @Published private(set) var scenePhase: ScenePhase = .active
    @Published private(set) var userProfile: UserProfile
    @Published private(set) var initialOnboardingStep: InitialOnboardingStep?
    @Published private(set) var launchFailure: LaunchFailure?
    @Published private(set) var isHomeMainMenuPresented = false
    @Published var notificationPermissionPrompt: NotificationPermissionPrompt?

    let container: DependencyContainer
    let router: AppRouter
    let analyticsStore: LocalAnalyticsStore
    private let notificationService: NotificationService
    private let dayCloseLiveActivityService: DayCloseLiveActivityService
    private var cancellables: Set<AnyCancellable> = []
    private var exchangeRateRefreshTask: Task<Void, Never>?
    private var hasTrackedInitialAppearance = false
    private var lastAppOpenTrackedAt: Date?

    var copy: AppCopy {
        appLanguage.copy
    }

    var preferredColorScheme: ColorScheme? {
        appThemeMode.preferredColorScheme
    }

    var isQuickEntryAutoOpenAvailable: Bool {
        container.transactionStore.streak().pictureLevel >= 3
    }

    var isAuthenticated: Bool {
        container.authService?.getCurrentSession() != nil
    }

    var currentAuthUserId: UUID? {
        container.authService?.getCurrentUserId()
    }

    var currentAuthEmail: String? {
        container.authService?.getCurrentUserEmail()
    }

    var currentAuthCreatedAt: Date? {
        container.authService?.getCurrentUserCreatedAt()
    }

    var lastAuthErrorMessage: String? {
        guard let error = container.authService?.getLastAuthError() else { return nil }
        return copy.authErrorMessage(error)
    }

    var isSyncEnabled: Bool {
        isAuthenticated && container.transactionSyncService != nil
    }

    func setHomeMainMenuPresented(_ isPresented: Bool) {
        guard isHomeMainMenuPresented != isPresented else { return }
        isHomeMainMenuPresented = isPresented
    }

    init(
        container: DependencyContainer,
        router: AppRouter,
        launchFailure: LaunchFailure? = nil
    ) {
        self.container = container
        self.router = router
        self.analyticsStore = container.analyticsStore
        self.launchFailure = launchFailure
        self.notificationService = NotificationService(
            transactionStore: container.transactionStore,
            userProfileRepository: container.userProfileRepository,
            appSettingsRepository: container.appSettingsRepository
        )
        self.dayCloseLiveActivityService = DayCloseLiveActivityService(
            transactionStore: container.transactionStore,
            userProfileRepository: container.userProfileRepository,
            appSettingsRepository: container.appSettingsRepository
        )
        self.userProfile = container.userProfileRepository.get()
        let persistedSettings = container.appSettingsRepository.get()
        self.appLanguage = AppLanguage.make(rawValue: persistedSettings.appLanguageRawValue)
        self.appThemeMode = AppThemeMode.make(rawValue: persistedSettings.appThemeModeRawValue)
        self.homeStreakStyle = HomeStreakStyle.make(rawValue: persistedSettings.homeStreakStyleRawValue)
        self.adminModeEnabled = persistedSettings.adminModeEnabled
        self.mockDataEnabled = persistedSettings.mockDataEnabled
        self.activeCurrencies = persistedSettings.activeCurrencies
        self.keepsCategoryPickerExpanded = persistedSettings.keepsCategoryPickerExpanded
        self.quickEntryAutoOpenEnabled = persistedSettings.quickEntryAutoOpenEnabled
        let persistedAccounts = container.accountRepository.getAll()
        self.accounts = persistedAccounts
        self.accountsEnabled = persistedAccounts.contains { $0.isActive }
        self.exchangeRateSnapshot = ExchangeRateSnapshotStorage(repository: container.appSettingsRepository).load()
        let legacyOnboardingCompleted = self.userProfile.onboardingCompleted
        let initialHomeOnboardingCompleted = container.appSettingsRepository.getValue(for: CoachStorageKeys.initialHomeOnboardingCompleted) == "1"

        if initialHomeOnboardingCompleted == false, legacyOnboardingCompleted {
            container.appSettingsRepository.saveValue("1", for: CoachStorageKeys.initialHomeOnboardingCompleted)
        }

        self.initialOnboardingStep = (initialHomeOnboardingCompleted || legacyOnboardingCompleted) ? nil : .welcome

        router.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        router.$selectedScreen
            .dropFirst()
            .sink { [weak self] screen in
                self?.trackScreenOpen(screen)
            }
            .store(in: &cancellables)

        container.transactionStore.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        container.transactionStore.$transactions
            .dropFirst()
            .sink { [weak self] _ in
                self?.refreshNotificationsAfterTransactionChange()
            }
            .store(in: &cancellables)

        container.authService?.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        container.transactionSyncService?.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        guard launchFailure == nil else { return }

        trackInstallIfNeeded()

        if initialOnboardingStep == .welcome {
            analyticsStore.track("onboarding_started")
        }

        refreshExchangeRatesIfNeeded()
        scheduleNotificationRefresh()
        restoreBackupSessionIfAvailable()
    }

    static func bootstrap() -> AppEnvironment {
        let router = AppRouter()

        do {
            let container = try DependencyContainer.makeLiveOrThrow()
            return AppEnvironment(container: container, router: router)
        } catch {
            assertionFailure("Failed to create live container: \(error)")
            return AppEnvironment(
                container: DependencyContainer.makePreview(),
                router: router,
                launchFailure: LaunchFailure(
                    title: AppLanguage.english.copy.persistenceFailureTitle,
                    message: AppLanguage.english.copy.persistenceFailureMessage
                )
            )
        }
    }

    @discardableResult
    func signUpForBackup(email: String, password: String) async -> Bool {
        guard let authService = container.authService else {
            print("Supabase auth skipped: missing config")
            return false
        }

        guard let session = await authService.signUp(email: email, password: password) else {
            return false
        }

        await finishBackupAuth(session: session)
        return true
    }

    @discardableResult
    func signInForBackup(email: String, password: String) async -> Bool {
        guard let authService = container.authService else {
            print("Supabase auth skipped: missing config")
            return false
        }

        guard let session = await authService.signIn(email: email, password: password) else {
            return false
        }

        await finishBackupAuth(session: session)
        return true
    }

    func signOutFromBackup() {
        container.authService?.signOut()
        objectWillChange.send()
    }

    @discardableResult
    func updateBackupEmail(_ email: String) async -> Bool {
        guard let authService = container.authService else {
            print("Supabase email update skipped: missing config")
            return false
        }

        let didUpdate = await authService.updateEmail(email)
        if didUpdate {
            objectWillChange.send()
        }
        return didUpdate
    }

    @discardableResult
    func updateBackupPassword(_ password: String) async -> Bool {
        guard let authService = container.authService else {
            print("Supabase password update skipped: missing config")
            return false
        }

        return await authService.updatePassword(password)
    }

    @discardableResult
    func deleteBackupAccount() async -> Bool {
        guard let authService = container.authService else {
            print("Supabase account delete skipped: missing config")
            return false
        }

        let didDelete = await authService.deleteAccount()
        if didDelete {
            objectWillChange.send()
        }
        return didDelete
    }

    private func restoreBackupSessionIfAvailable() {
        guard let authService = container.authService else { return }

        Task {
            guard let session = await authService.restoreSessionIfAvailable() else { return }
            await finishBackupAuth(session: session)
        }
    }

    private func finishBackupAuth(session: AuthService.Session) async {
        container.transactionRepository.assignGuestTransactions(to: session.userId)
        container.transactionStore.load()
        await container.authService?.upsertProfile(from: container.userProfileRepository.get())
        await container.transactionSyncService?.syncTransactions()
    }

    func applyLanguage(_ language: AppLanguage) {
        appLanguage = language
        let userProfile = container.userProfileRepository.get()
        saveUserProfile(
            UserProfile(
                id: userProfile.id,
                createdAt: userProfile.createdAt,
                updatedAt: Date(),
                language: language.rawValue,
                timezoneIdentifier: userProfile.timezoneIdentifier,
                baseCurrency: userProfile.baseCurrency,
                onboardingCompleted: userProfile.onboardingCompleted,
                remindersEnabled: userProfile.remindersEnabled
            )
        )
        persistSettings()
        scheduleNotificationRefresh()
    }

    func applyHomeStreakStyle(_ style: HomeStreakStyle) {
        homeStreakStyle = style
        persistSettings()
    }

    func applyThemeMode(_ themeMode: AppThemeMode) {
        appThemeMode = themeMode
        persistSettings()
    }

    func applyAdminMode(_ isEnabled: Bool) {
        adminModeEnabled = isEnabled
        persistSettings()
    }

    func applyMockDataEnabled(_ isEnabled: Bool) {
        mockDataEnabled = isEnabled
        persistSettings()
        container.transactionStore.setMockDataEnabled(isEnabled)
    }

    func applyKeepsCategoryPickerExpanded(_ isEnabled: Bool) {
        keepsCategoryPickerExpanded = isEnabled
        persistSettings()
    }

    func applyQuickEntryAutoOpenEnabled(_ isEnabled: Bool) {
        quickEntryAutoOpenEnabled = isEnabled
        persistSettings()
    }

    func applyAccountsEnabled(_ isEnabled: Bool) {
        accountsEnabled = isEnabled
        persistSettings()
    }

    var activeAccounts: [Account] {
        accounts.filter(\.isActive).sorted { $0.sortOrder < $1.sortOrder }
    }

    var canAddAccount: Bool {
        accounts.count < Account.maxAccounts
    }

    func addAccount() {
        guard canAddAccount else { return }

        let now = Date()
        let id = UUID().uuidString
        let sortOrder = (accounts.map(\.sortOrder).max() ?? -1) + 1
        let accountNumber = accounts.count + 1
        let account = Account(
            id: id,
            code: "custom-\(id)",
            name: "\(copy.account) \(accountNumber)",
            sortOrder: sortOrder,
            isSystem: false,
            isActive: true,
            createdAt: now,
            updatedAt: now,
            deletedAt: nil
        )

        container.accountRepository.insert(account)
        accounts = container.accountRepository.getAll()
        accountsEnabled = accounts.contains { $0.isActive }
        persistSettings()
    }

    func setAccountEnabled(id: String, isEnabled: Bool) {
        guard let account = accounts.first(where: { $0.id == id }) else { return }
        saveAccount(
            Account(
                id: account.id,
                code: account.code,
                name: account.name,
                sortOrder: account.sortOrder,
                isSystem: account.isSystem,
                isActive: isEnabled,
                createdAt: account.createdAt,
                updatedAt: Date(),
                deletedAt: account.deletedAt
            )
        )
    }

    func renameAccount(id: String, name: String) {
        guard let account = accounts.first(where: { $0.id == id }) else { return }
        let trimmedName = Account.normalizedName(name)
        guard trimmedName.isEmpty == false else { return }

        saveAccount(
            Account(
                id: account.id,
                code: account.code,
                name: trimmedName,
                sortOrder: account.sortOrder,
                isSystem: account.isSystem,
                isActive: account.isActive,
                createdAt: account.createdAt,
                updatedAt: Date(),
                deletedAt: account.deletedAt
            )
        )
    }

    func canDeleteAccount(_ account: Account) -> Bool {
        account.id != Account.mainID
    }

    func deleteAccount(id: String) {
        guard
            let account = accounts.first(where: { $0.id == id }),
            canDeleteAccount(account)
        else {
            return
        }

        container.transactionStore.moveTransactions(fromAccountID: id, toAccountID: Account.mainID)
        container.accountRepository.delete(id: id)
        accounts = container.accountRepository.getAll()
        accountsEnabled = accounts.contains { $0.isActive }
        persistSettings()
    }

    func applyBaseCurrency(_ currencyCode: String) {
        if activeCurrencies.contains(currencyCode) == false {
            var updatedCurrencies = activeCurrencies
            if updatedCurrencies.count >= SettingsViewModel.maxActiveCurrencies {
                if let previousBaseIndex = updatedCurrencies.firstIndex(of: userProfile.baseCurrency) {
                    updatedCurrencies.remove(at: previousBaseIndex)
                } else if updatedCurrencies.isEmpty == false {
                    updatedCurrencies.removeFirst()
                }
            }

            updatedCurrencies.append(currencyCode)
            activeCurrencies = SettingsViewModel.supportedCurrencies.filter { updatedCurrencies.contains($0) }
            persistSettings()
        }

        let userProfile = userProfile
        saveUserProfile(
            UserProfile(
                id: userProfile.id,
                createdAt: userProfile.createdAt,
                updatedAt: Date(),
                language: userProfile.language,
                timezoneIdentifier: userProfile.timezoneIdentifier,
                baseCurrency: currencyCode,
                onboardingCompleted: userProfile.onboardingCompleted,
                remindersEnabled: userProfile.remindersEnabled
            )
        )
    }

    func setCurrencyEnabled(_ currencyCode: String, isEnabled: Bool) {
        let supportedCurrencies = SettingsViewModel.supportedCurrencies
        guard supportedCurrencies.contains(currencyCode) else { return }

        var updatedCurrencies = activeCurrencies

        if isEnabled {
            guard updatedCurrencies.contains(currencyCode) == false else { return }
            guard updatedCurrencies.count < SettingsViewModel.maxActiveCurrencies else { return }
            updatedCurrencies.append(currencyCode)
        } else {
            guard updatedCurrencies.count > 1 else { return }
            updatedCurrencies.removeAll { $0 == currencyCode }
        }

        activeCurrencies = supportedCurrencies.filter { updatedCurrencies.contains($0) }
        persistSettings()

        if activeCurrencies.contains(userProfile.baseCurrency) == false, let fallbackCurrency = activeCurrencies.first {
            applyBaseCurrency(fallbackCurrency)
        }
    }

    func applyRemindersEnabled(_ isEnabled: Bool) {
        if isEnabled {
            Task { [weak self] in
                guard let self else { return }
                let status = await notificationService.notificationAuthorizationStatus()
                let granted = await notificationService.requestAuthorizationIfNeeded()
                await MainActor.run {
                    self.analyticsStore.track(granted ? "notification_permission_allowed" : "notification_permission_denied")
                    self.updateRemindersEnabled(granted)
                    if granted == false, status == .denied || status == .notDetermined {
                        self.notificationPermissionPrompt = NotificationPermissionPrompt(
                            title: self.copy.notificationsDisabledTitle,
                            message: self.copy.notificationsDisabledMessage,
                            actionTitle: self.copy.openSystemSettings
                        )
                    }
                }
                await notificationService.refreshScheduledNotifications()
            }
            return
        }

        updateRemindersEnabled(false)
        scheduleNotificationRefresh()
    }

    func applyTimezoneIdentifier(_ timezoneIdentifier: String) {
        let userProfile = userProfile
        saveUserProfile(
            UserProfile(
                id: userProfile.id,
                createdAt: userProfile.createdAt,
                updatedAt: Date(),
                language: userProfile.language,
                timezoneIdentifier: timezoneIdentifier,
                baseCurrency: userProfile.baseCurrency,
                onboardingCompleted: userProfile.onboardingCompleted,
                remindersEnabled: userProfile.remindersEnabled
            )
        )
        scheduleNotificationRefresh()
    }

    var canAddCategory: Bool {
        container.transactionStore.categories.count < Category.maxCategories
    }

    func addCategory(name: String, icon: String, colorHex: String) {
        guard canAddCategory else { return }

        let category = Category(name: name, icon: icon, colorHex: colorHex)
        container.transactionStore.addCategory(category)
        saveCategoryAliasIfNeeded(phrase: name, categoryID: category.id)
    }

    func updateCategory(id: UUID, name: String, icon: String, colorHex: String) {
        let category = Category(id: id, name: name, icon: icon, colorHex: colorHex)
        container.transactionStore.updateCategory(category)
        saveCategoryAliasIfNeeded(phrase: name, categoryID: category.id)
    }

    func deleteCategory(id: UUID) {
        container.transactionStore.deleteCategory(id: id)
    }

    func updateScenePhase(_ phase: ScenePhase) {
        scenePhase = phase

        if phase == .background {
            Task {
                await container.transactionSyncService?.syncTransactions()
            }
            return
        }

        guard phase == .active else { return }
        trackAppOpenIfNeeded()
        dayCloseLiveActivityService.appBecameActive()
        refreshExchangeRatesIfNeeded()
        scheduleNotificationRefresh()
    }

    func handleRootViewAppeared() {
        guard hasTrackedInitialAppearance == false else { return }
        hasTrackedInitialAppearance = true
        trackAppOpenIfNeeded()
        dayCloseLiveActivityService.appBecameActive()
    }

    func handleDeepLink(_ url: URL) {
        guard dayCloseLiveActivityService.handle(url: url) else { return }

        if url.scheme == "iggu", url.host == "live-activity", url.path == "/add-entry" {
            router.triggerPrimaryAction(kind: .expense)
        }
    }

    func convertedMinorUnits(_ amountMinorUnits: Int, from sourceCurrencyCode: String, to targetCurrencyCode: String) -> Int {
        guard sourceCurrencyCode != targetCurrencyCode else { return amountMinorUnits }
        guard let exchangeRateSnapshot else { return amountMinorUnits }

        let baseCode = exchangeRateSnapshot.baseCurrencyCode
        guard
            let sourceToBase = usdRelativeRate(for: sourceCurrencyCode, baseCode: baseCode, rates: exchangeRateSnapshot.rates),
            let targetToBase = usdRelativeRate(for: targetCurrencyCode, baseCode: baseCode, rates: exchangeRateSnapshot.rates),
            sourceToBase > 0,
            targetToBase > 0
        else {
            return amountMinorUnits
        }

        let sourceAmount = Decimal(amountMinorUnits) / 100
        let baseAmount = sourceAmount / Decimal(sourceToBase)
        let targetAmount = baseAmount * Decimal(targetToBase)
        let roundedMinorUnits = (targetAmount * 100).roundedDecimal()
        return NSDecimalNumber(decimal: roundedMinorUnits).intValue
    }

    private func saveCategoryAliasIfNeeded(phrase: String, categoryID: UUID) {
        let normalizedPhrase = phrase.normalizedAliasPhrase()
        guard normalizedPhrase.isEmpty == false else { return }

        let existingAliases = container.categoryAliasRepository.getAll()
        guard existingAliases.contains(where: {
            $0.phrase.normalizedAliasPhrase() == normalizedPhrase && $0.categoryID == categoryID
        }) == false else {
            return
        }
        guard existingAliases.count < CategoryAlias.maxAliases else { return }

        container.categoryAliasRepository.save(
            CategoryAlias(phrase: phrase, categoryID: categoryID)
        )
    }

    func refreshExchangeRatesIfNeeded(force: Bool = false) {
        if force == false,
           let exchangeRateSnapshot,
           exchangeRateSnapshot.shouldRefresh == false,
           exchangeRateSnapshot.rates["USDT"] != nil {
            return
        }

        exchangeRateRefreshTask?.cancel()
        exchangeRateRefreshTask = Task { [weak self] in
            await self?.refreshExchangeRates(force: force)
        }
    }

    func advanceInitialOnboardingFromWelcome() {
        guard initialOnboardingStep == .welcome else { return }
        initialOnboardingStep = .currency
    }

    func completeInitialOnboardingManifest() {
        guard initialOnboardingStep == .manifest else { return }
        initialOnboardingStep = .currency
    }

    func completeInitialOnboardingCurrency(_ currencyCode: String) {
        guard initialOnboardingStep == .currency else { return }
        applyInitialOnboardingBaseCurrency(currencyCode)
        initialOnboardingStep = .notifications
    }

    func requestInitialOnboardingNotifications() {
        guard initialOnboardingStep == .notifications else { return }

        Task { [weak self] in
            guard let self else { return }
            let granted = await notificationService.requestAuthorizationIfNeeded()

            await MainActor.run {
                self.analyticsStore.track(granted ? "notification_permission_allowed" : "notification_permission_denied")
                self.updateRemindersEnabled(granted)
                self.advanceInitialOnboardingToInterfaceIntro()
            }

            await notificationService.refreshScheduledNotifications()
        }
    }

    func skipInitialOnboardingNotifications() {
        guard initialOnboardingStep == .notifications else { return }
        updateRemindersEnabled(false)
        advanceInitialOnboardingToInterfaceIntro()
        scheduleNotificationRefresh()
    }

    func completeInitialInterfaceIntro() {
        guard initialOnboardingStep == .interfaceIntro else { return }
        completeInitialOnboarding()
    }

    func resetOnboardingProgress() {
        initialOnboardingStep = .welcome
        analyticsStore.track("onboarding_started", metadata: ["source": "settings_reset"])
        container.appSettingsRepository.saveValue(nil, for: CoachStorageKeys.initialHomeOnboardingCompleted)

        let profile = userProfile
        saveUserProfile(
            UserProfile(
                id: profile.id,
                createdAt: profile.createdAt,
                updatedAt: Date(),
                language: profile.language,
                timezoneIdentifier: profile.timezoneIdentifier,
                baseCurrency: profile.baseCurrency,
                onboardingCompleted: false,
                remindersEnabled: profile.remindersEnabled
            )
        )
    }

    private func completeInitialOnboarding() {
        container.appSettingsRepository.saveValue("1", for: CoachStorageKeys.initialHomeOnboardingCompleted)

        let profile = userProfile
        saveUserProfile(
            UserProfile(
                id: profile.id,
                createdAt: profile.createdAt,
                updatedAt: Date(),
                language: profile.language,
                timezoneIdentifier: profile.timezoneIdentifier,
                baseCurrency: profile.baseCurrency,
                onboardingCompleted: true,
                remindersEnabled: profile.remindersEnabled
            )
        )

        router.open(.home)
        initialOnboardingStep = nil
        analyticsStore.track("onboarding_completed")
    }

    private func applyInitialOnboardingBaseCurrency(_ currencyCode: String) {
        let selectedCurrency = SettingsViewModel.supportedCurrencies.contains(currencyCode) ? currencyCode : "USD"
        activeCurrencies = [selectedCurrency]

        let profile = userProfile
        saveUserProfile(
            UserProfile(
                id: profile.id,
                createdAt: profile.createdAt,
                updatedAt: Date(),
                language: profile.language,
                timezoneIdentifier: profile.timezoneIdentifier,
                baseCurrency: selectedCurrency,
                onboardingCompleted: profile.onboardingCompleted,
                remindersEnabled: profile.remindersEnabled
            )
        )

        persistSettings()
    }

    private func advanceInitialOnboardingToInterfaceIntro() {
        router.open(.home)
        initialOnboardingStep = .interfaceIntro
    }

    func dismissNotificationPermissionPrompt() {
        notificationPermissionPrompt = nil
    }

    @MainActor
    private func refreshExchangeRates(force: Bool) async {
        if force == false,
           let exchangeRateSnapshot,
           exchangeRateSnapshot.shouldRefresh == false,
           exchangeRateSnapshot.rates["USDT"] != nil {
            return
        }

        do {
            let snapshot = try await OpenExchangeRateClient().fetchLatest(baseCurrencyCode: "USD")
            var mergedRates = snapshot.rates

            if let usdtPerUSD = try? await CoinbaseExchangeRateClient().fetchUSDTPerUSD(), usdtPerUSD > 0 {
                mergedRates["USDT"] = usdtPerUSD
            }

            let mergedSnapshot = ExchangeRateSnapshot(
                baseCurrencyCode: snapshot.baseCurrencyCode,
                rates: mergedRates,
                fetchedAt: snapshot.fetchedAt,
                nextRefreshAt: snapshot.nextRefreshAt
            )
            exchangeRateSnapshot = mergedSnapshot
            ExchangeRateSnapshotStorage(repository: container.appSettingsRepository).save(mergedSnapshot)
        } catch {
            if exchangeRateSnapshot == nil {
                exchangeRateSnapshot = ExchangeRateSnapshotStorage(repository: container.appSettingsRepository).load()
            }
        }
    }

    private func persistSettings() {
        container.appSettingsRepository.save(
            PersistedAppSettings(
                appLanguageRawValue: appLanguage.rawValue,
                appThemeModeRawValue: appThemeMode.rawValue,
                homeStreakStyleRawValue: homeStreakStyle.rawValue,
                adminModeEnabled: adminModeEnabled,
                mockDataEnabled: mockDataEnabled,
                activeCurrencies: activeCurrencies,
                keepsCategoryPickerExpanded: keepsCategoryPickerExpanded,
                accountsEnabled: accountsEnabled,
                quickEntryAutoOpenEnabled: quickEntryAutoOpenEnabled
            )
        )
    }

    private func saveAccount(_ account: Account) {
        container.accountRepository.update(account)
        accounts = container.accountRepository.getAll()
        accountsEnabled = accounts.contains { $0.isActive }
        persistSettings()
    }

    private func saveUserProfile(_ userProfile: UserProfile) {
        container.userProfileRepository.save(userProfile)
        self.userProfile = userProfile
    }

    private func updateRemindersEnabled(_ isEnabled: Bool) {
        let userProfile = userProfile
        saveUserProfile(
            UserProfile(
                id: userProfile.id,
                createdAt: userProfile.createdAt,
                updatedAt: Date(),
                language: userProfile.language,
                timezoneIdentifier: userProfile.timezoneIdentifier,
                baseCurrency: userProfile.baseCurrency,
                onboardingCompleted: userProfile.onboardingCompleted,
                remindersEnabled: isEnabled
            )
        )
    }

    private func scheduleNotificationRefresh() {
        Task { [notificationService] in
            await notificationService.refreshScheduledNotifications()
        }
    }

    private func refreshNotificationsAfterTransactionChange() {
        Task { [dayCloseLiveActivityService] in
            dayCloseLiveActivityService.transactionsChanged()
        }

        Task { [notificationService] in
            await notificationService.syncAfterTransactionsChanged()
        }
    }

    private func usdRelativeRate(for currencyCode: String, baseCode: String, rates: [String: Double]) -> Double? {
        if currencyCode == baseCode {
            return 1
        }

        if currencyCode.uppercased() == "USDT" {
            return rates["USDT"] ?? 1
        }

        return rates[currencyCode]
    }

    private func trackScreenOpen(_ screen: AppScreen) {
        switch screen {
        case .settings:
            analyticsStore.track("settings_opened")
        case .history:
            analyticsStore.track("history_opened")
        case .overview:
            analyticsStore.track("picture_opened")
        default:
            break
        }
    }

    private func trackAppOpenIfNeeded(now: Date = Date()) {
        if let lastAppOpenTrackedAt, now.timeIntervalSince(lastAppOpenTrackedAt) < 5 {
            return
        }

        lastAppOpenTrackedAt = now
        analyticsStore.track("app_open")
        trackRetentionIfNeeded(now: now)
    }

    private func trackInstallIfNeeded(now: Date = Date()) {
        let installDateKey = AnalyticsStorageKeys.installDate
        let installTrackedKey = AnalyticsStorageKeys.installTracked

        if container.appSettingsRepository.getValue(for: installDateKey) == nil {
            container.appSettingsRepository.saveValue(Self.analyticsDateFormatter.string(from: now), for: installDateKey)
        }

        if container.appSettingsRepository.getValue(for: installTrackedKey) != "true" {
            analyticsStore.track("install")
            container.appSettingsRepository.saveValue("true", for: installTrackedKey)
        }
    }

    private func trackRetentionIfNeeded(now: Date = Date()) {
        guard
            let installDateRawValue = container.appSettingsRepository.getValue(for: AnalyticsStorageKeys.installDate),
            let installDate = Self.analyticsDateFormatter.date(from: installDateRawValue)
        else {
            return
        }

        let calendar = Calendar.current
        let installDay = calendar.startOfDay(for: installDate)
        let currentDay = calendar.startOfDay(for: now)
        guard let dayNumber = calendar.dateComponents([.day], from: installDay, to: currentDay).day.map({ $0 + 1 }) else { return }
        guard (2...7).contains(dayNumber) else { return }

        let retentionTrackedKey = AnalyticsStorageKeys.retentionTracked(day: dayNumber)
        guard container.appSettingsRepository.getValue(for: retentionTrackedKey) != "true" else { return }

        analyticsStore.track("day\(dayNumber)_retained")
        container.appSettingsRepository.saveValue("true", for: retentionTrackedKey)
    }

    private static let analyticsDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

struct ExchangeRateSnapshot: Codable, Equatable {
    let baseCurrencyCode: String
    let rates: [String: Double]
    let fetchedAt: Date
    let nextRefreshAt: Date

    var shouldRefresh: Bool {
        Date() >= nextRefreshAt
    }
}

struct ExchangeRateSnapshotStorage {
    private let repository: AppSettingsRepository

    init(repository: AppSettingsRepository) {
        self.repository = repository
    }

    func load() -> ExchangeRateSnapshot? {
        guard let rawValue = repository.getValue(for: ExchangeRateStorageKeys.snapshot) else {
            return nil
        }

        guard let data = rawValue.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ExchangeRateSnapshot.self, from: data)
    }

    func save(_ snapshot: ExchangeRateSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot),
              let rawValue = String(data: data, encoding: .utf8) else {
            return
        }

        repository.saveValue(rawValue, for: ExchangeRateStorageKeys.snapshot)
    }
}

enum ExchangeRateStorageKeys {
    static let snapshot = "exchange.snapshot"
}

enum CoachStorageKeys {
    static let initialHomeOnboardingCompleted = "coach.initialHomeOnboardingCompleted"
}

enum AnalyticsStorageKeys {
    static let installDate = "analytics.installDate"
    static let installTracked = "analytics.installTracked"

    static func retentionTracked(day: Int) -> String {
        "analytics.retention.day\(day).tracked"
    }
}

struct OpenExchangeRateResponse: Decodable {
    let result: String
    let time_last_update_unix: TimeInterval
    let time_next_update_unix: TimeInterval
    let base_code: String
    let rates: [String: Double]
}

struct OpenExchangeRateClient {
    func fetchLatest(baseCurrencyCode: String) async throws -> ExchangeRateSnapshot {
        guard let url = URL(string: "https://open.er-api.com/v6/latest/\(baseCurrencyCode)") else {
            throw URLError(.badURL)
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let payload = try JSONDecoder().decode(OpenExchangeRateResponse.self, from: data)
        guard payload.result == "success" else {
            throw URLError(.cannotParseResponse)
        }

        let fetchedAt = Date(timeIntervalSince1970: payload.time_last_update_unix)
        let sourceNextRefreshAt = Date(timeIntervalSince1970: payload.time_next_update_unix)
        let localNextRefreshAt = Date().addingTimeInterval(60 * 60)

        return ExchangeRateSnapshot(
            baseCurrencyCode: payload.base_code,
            rates: payload.rates,
            fetchedAt: fetchedAt,
            nextRefreshAt: min(sourceNextRefreshAt, localNextRefreshAt)
        )
    }
}

struct CoinbaseExchangeRatesResponse: Decodable {
    let data: CoinbaseExchangeRatesPayload
}

struct CoinbaseExchangeRatesPayload: Decodable {
    let currency: String
    let rates: [String: String]
}

struct CoinbaseExchangeRateClient {
    func fetchUSDTPerUSD() async throws -> Double {
        guard let url = URL(string: "https://api.coinbase.com/v2/exchange-rates?currency=USDT") else {
            throw URLError(.badURL)
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let payload = try JSONDecoder().decode(CoinbaseExchangeRatesResponse.self, from: data)
        guard payload.data.currency.uppercased() == "USDT" else {
            throw URLError(.cannotParseResponse)
        }

        guard
            let usdtToUSDString = payload.data.rates["USD"],
            let usdtToUSD = Double(usdtToUSDString),
            usdtToUSD > 0
        else {
            throw URLError(.cannotParseResponse)
        }

        // Our main fiat snapshot is USD-based, so we need "how many USDT for 1 USD".
        return 1 / usdtToUSD
    }
}

private extension Decimal {
    func roundedDecimal() -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, 0, .plain)
        return result
    }
}
