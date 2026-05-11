import Foundation

struct DependencyContainer {
    let localStore: MockLocalStore
    let transactionRepository: TransactionRepository
    let accountRepository: AccountRepository
    let categoryRepository: CategoryRepository
    let streakRepository: StreakRepository
    let categoryAliasRepository: CategoryAliasRepository
    let userProfileRepository: UserProfileRepository
    let appSettingsRepository: AppSettingsRepository
    let analyticsStore: LocalAnalyticsStore
    let transactionStore: TransactionStore
    let authService: AuthService?
    let transactionSyncService: TransactionSyncService?
    let mockTransactionsSeed: [Transaction]

    @MainActor
    static func makePreview() -> DependencyContainer {
        let localStore = MockLocalStore.preview
        let repository = InMemoryTransactionRepository(transactions: localStore.transactions)
        let accountRepository = InMemoryAccountRepository()
        let categoryRepository = InMemoryCategoryRepository(categories: localStore.categories)
        let streakRepository = InMemoryStreakRepository(streak: localStore.streak)
        let categoryAliasRepository = InMemoryCategoryAliasRepository()
        let userProfileRepository = InMemoryUserProfileRepository(userProfile: localStore.user)
        let appSettingsRepository = InMemoryAppSettingsRepository(
            settings: PersistedAppSettings(
                appLanguageRawValue: localStore.user.language,
                appThemeModeRawValue: AppThemeMode.system.rawValue,
                homeStreakStyleRawValue: HomeStreakStyle.original.rawValue,
                adminModeEnabled: false,
                mockDataEnabled: true,
                activeCurrencies: SettingsViewModel.defaultActiveCurrencies,
                keepsCategoryPickerExpanded: false,
                accountsEnabled: false,
                quickEntryAutoOpenEnabled: true
            )
        )
        let analyticsStore = LocalAnalyticsStore(repository: appSettingsRepository)
        let supabaseConfig = SupabaseConfig.load()
        let authService = supabaseConfig.map { AuthService(config: $0) }
        let transactionSyncService = zipOptional(supabaseConfig, authService).map { config, authService in
            TransactionSyncService(
                config: config,
                authService: authService,
                transactionRepository: repository
            )
        }
        let store = TransactionStore(
            repository: repository,
            categoryRepository: categoryRepository,
            streakRepository: streakRepository,
            mockTransactions: localStore.transactions,
            analyticsStore: analyticsStore
        )
        return DependencyContainer(
            localStore: localStore,
            transactionRepository: repository,
            accountRepository: accountRepository,
            categoryRepository: categoryRepository,
            streakRepository: streakRepository,
            categoryAliasRepository: categoryAliasRepository,
            userProfileRepository: userProfileRepository,
            appSettingsRepository: appSettingsRepository,
            analyticsStore: analyticsStore,
            transactionStore: store,
            authService: authService,
            transactionSyncService: transactionSyncService,
            mockTransactionsSeed: localStore.transactions
        )
    }

    @MainActor
    static func makeLiveOrThrow() throws -> DependencyContainer {
        let localStore = MockLocalStore.preview
        let liveDefaultUserProfile = makeLiveDefaultUserProfile()

        let database = try SQLiteDatabase(url: try SQLiteDatabase.liveURL())
        let transactionRepository = SQLiteTransactionRepository(database: database)
        let accountRepository = SQLiteAccountRepository(database: database)
        let categoryRepository = SQLiteCategoryRepository(database: database, seedCategories: localStore.categories)
        let streakRepository = SQLiteStreakRepository(database: database, fallbackStreak: Streak())
        let categoryAliasRepository = SQLiteCategoryAliasRepository(database: database)
        let userProfileRepository = SQLiteUserProfileRepository(
            database: database,
            defaultUserProfile: liveDefaultUserProfile
        )
        let appSettingsRepository = SQLiteAppSettingsRepository(
            database: database,
            defaultSettings: PersistedAppSettings(
                appLanguageRawValue: liveDefaultUserProfile.language,
                appThemeModeRawValue: AppThemeMode.system.rawValue,
                homeStreakStyleRawValue: HomeStreakStyle.original.rawValue,
                adminModeEnabled: false,
                mockDataEnabled: false,
                activeCurrencies: [liveDefaultUserProfile.baseCurrency],
                keepsCategoryPickerExpanded: false,
                accountsEnabled: false,
                quickEntryAutoOpenEnabled: true
            )
        )
        let analyticsStore = LocalAnalyticsStore(repository: appSettingsRepository)
        let supabaseConfig = SupabaseConfig.load()
        let authService = supabaseConfig.map { AuthService(config: $0) }
        let transactionSyncService = zipOptional(supabaseConfig, authService).map { config, authService in
            TransactionSyncService(
                config: config,
                authService: authService,
                transactionRepository: transactionRepository
            )
        }
        repairPreviewBootstrapIfNeeded(
            previewUserID: localStore.user.id,
            transactionRepository: transactionRepository,
            streakRepository: streakRepository,
            userProfileRepository: userProfileRepository,
            appSettingsRepository: appSettingsRepository
        )

        let persistedUserProfile = userProfileRepository.get()
        let persistedSettings = normalizedSettings(
            appSettingsRepository.get(),
            baseCurrency: persistedUserProfile.baseCurrency
        )
        let persistedAccounts = accountRepository.getAll()
        let initialSettings = PersistedAppSettings(
            appLanguageRawValue: persistedSettings.appLanguageRawValue,
            appThemeModeRawValue: persistedSettings.appThemeModeRawValue,
            homeStreakStyleRawValue: persistedSettings.homeStreakStyleRawValue,
            adminModeEnabled: persistedSettings.adminModeEnabled,
            mockDataEnabled: false,
            activeCurrencies: persistedSettings.activeCurrencies,
            keepsCategoryPickerExpanded: persistedSettings.keepsCategoryPickerExpanded,
            accountsEnabled: persistedAccounts.contains { $0.isActive },
            quickEntryAutoOpenEnabled: persistedSettings.quickEntryAutoOpenEnabled
        )
        appSettingsRepository.save(initialSettings)

        let store = TransactionStore(
            repository: transactionRepository,
            categoryRepository: categoryRepository,
            streakRepository: streakRepository,
            mockTransactions: localStore.transactions,
            analyticsStore: analyticsStore,
            appSettingsRepository: appSettingsRepository,
            isMockDataEnabled: initialSettings.mockDataEnabled
        )

        return DependencyContainer(
            localStore: localStore,
            transactionRepository: transactionRepository,
            accountRepository: accountRepository,
            categoryRepository: categoryRepository,
            streakRepository: streakRepository,
            categoryAliasRepository: categoryAliasRepository,
            userProfileRepository: userProfileRepository,
            appSettingsRepository: appSettingsRepository,
            analyticsStore: analyticsStore,
            transactionStore: store,
            authService: authService,
            transactionSyncService: transactionSyncService,
            mockTransactionsSeed: localStore.transactions
        )
    }

    private static func makeLiveDefaultUserProfile() -> UserProfile {
        let now = Date()
        return UserProfile(
            id: UUID(),
            createdAt: now,
            updatedAt: now,
            language: AppLanguage.english.rawValue,
            timezoneIdentifier: TimeZone.current.identifier,
            baseCurrency: "USD",
            onboardingCompleted: false,
            remindersEnabled: false
        )
    }

    private static func normalizedSettings(
        _ settings: PersistedAppSettings,
        baseCurrency: String
    ) -> PersistedAppSettings {
        let supportedCurrencies = SettingsViewModel.supportedCurrencies
        let validActiveCurrencies = settings.activeCurrencies.filter { supportedCurrencies.contains($0) }
        let activeCurrencies: [String]

        if validActiveCurrencies.isEmpty || validActiveCurrencies.count > SettingsViewModel.maxActiveCurrencies {
            activeCurrencies = supportedCurrencies.contains(baseCurrency) ? [baseCurrency] : ["USD"]
        } else {
            activeCurrencies = supportedCurrencies.filter { validActiveCurrencies.contains($0) }
        }

        return PersistedAppSettings(
            appLanguageRawValue: settings.appLanguageRawValue,
            appThemeModeRawValue: settings.appThemeModeRawValue,
            homeStreakStyleRawValue: settings.homeStreakStyleRawValue,
            adminModeEnabled: settings.adminModeEnabled,
            mockDataEnabled: false,
            activeCurrencies: activeCurrencies,
            keepsCategoryPickerExpanded: settings.keepsCategoryPickerExpanded,
            accountsEnabled: settings.accountsEnabled,
            quickEntryAutoOpenEnabled: settings.quickEntryAutoOpenEnabled
        )
    }

    private static func repairPreviewBootstrapIfNeeded(
        previewUserID: UUID,
        transactionRepository: TransactionRepository,
        streakRepository: StreakRepository,
        userProfileRepository: UserProfileRepository,
        appSettingsRepository: AppSettingsRepository
    ) {
        let repairKey = "system.preview_bootstrap_repaired.v1"
        guard appSettingsRepository.getValue(for: repairKey) != "1" else { return }

        let profile = userProfileRepository.get()
        let settings = appSettingsRepository.get()
        let wasBootstrappedFromPreview = profile.id == previewUserID && profile.onboardingCompleted
        let hasInvalidCurrencyDefaults = settings.activeCurrencies.count > SettingsViewModel.maxActiveCurrencies

        guard wasBootstrappedFromPreview || hasInvalidCurrencyDefaults else {
            appSettingsRepository.saveValue("1", for: repairKey)
            return
        }

        userProfileRepository.save(
            UserProfile(
                id: profile.id,
                createdAt: profile.createdAt,
                updatedAt: Date(),
                language: AppLanguage(rawValue: profile.language)?.rawValue ?? AppLanguage.english.rawValue,
                timezoneIdentifier: profile.timezoneIdentifier,
                baseCurrency: SettingsViewModel.supportedCurrencies.contains(profile.baseCurrency) ? profile.baseCurrency : "USD",
                onboardingCompleted: wasBootstrappedFromPreview ? false : profile.onboardingCompleted,
                remindersEnabled: profile.remindersEnabled
            )
        )

        let baseCurrency = SettingsViewModel.supportedCurrencies.contains(profile.baseCurrency) ? profile.baseCurrency : "USD"
        appSettingsRepository.save(normalizedSettings(settings, baseCurrency: baseCurrency))
        appSettingsRepository.saveValue(nil, for: CoachStorageKeys.initialHomeOnboardingCompleted)
        appSettingsRepository.saveValue("1", for: repairKey)

        let activeTransactions = transactionRepository.getAll().filter { $0.deletedAt == nil }
        if wasBootstrappedFromPreview || activeTransactions.isEmpty {
            streakRepository.save(Streak())
        }
    }
}

private func zipOptional<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
    guard let a, let b else { return nil }
    return (a, b)
}
