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
    let mockTransactionsSeed: [Transaction]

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
                accountsEnabled: false
            )
        )
        let analyticsStore = LocalAnalyticsStore(repository: appSettingsRepository)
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
            mockTransactionsSeed: localStore.transactions
        )
    }

    static func makeLiveOrThrow() throws -> DependencyContainer {
        let localStore = MockLocalStore.preview

        let database = try SQLiteDatabase(url: try SQLiteDatabase.liveURL())
        let transactionRepository = SQLiteTransactionRepository(database: database)
        let accountRepository = SQLiteAccountRepository(database: database)
        let categoryRepository = SQLiteCategoryRepository(database: database, seedCategories: localStore.categories)
        let streakRepository = SQLiteStreakRepository(database: database, fallbackStreak: localStore.streak)
        let categoryAliasRepository = SQLiteCategoryAliasRepository(database: database)
        let userProfileRepository = SQLiteUserProfileRepository(
            database: database,
            defaultUserProfile: localStore.user
        )
        let appSettingsRepository = SQLiteAppSettingsRepository(
            database: database,
            defaultSettings: PersistedAppSettings(
                appLanguageRawValue: localStore.user.language,
                appThemeModeRawValue: AppThemeMode.system.rawValue,
                homeStreakStyleRawValue: HomeStreakStyle.original.rawValue,
                adminModeEnabled: false,
                mockDataEnabled: false,
                activeCurrencies: SettingsViewModel.defaultActiveCurrencies,
                keepsCategoryPickerExpanded: false,
                accountsEnabled: false
            )
        )
        let analyticsStore = LocalAnalyticsStore(repository: appSettingsRepository)
        let persistedSettings = appSettingsRepository.get()
        let persistedAccounts = accountRepository.getAll()
        let initialSettings = PersistedAppSettings(
            appLanguageRawValue: persistedSettings.appLanguageRawValue,
            appThemeModeRawValue: persistedSettings.appThemeModeRawValue,
            homeStreakStyleRawValue: persistedSettings.homeStreakStyleRawValue,
            adminModeEnabled: persistedSettings.adminModeEnabled,
            mockDataEnabled: false,
            activeCurrencies: persistedSettings.activeCurrencies,
            keepsCategoryPickerExpanded: persistedSettings.keepsCategoryPickerExpanded,
            accountsEnabled: persistedAccounts.contains { $0.isActive }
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
            mockTransactionsSeed: localStore.transactions
        )
    }
}
