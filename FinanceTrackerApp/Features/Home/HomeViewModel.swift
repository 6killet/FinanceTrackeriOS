import Combine
import Foundation

enum QuickTransactionKind: String, CaseIterable, Identifiable {
    case expense
    case income

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return AppLanguage.english.copy.expense
        case .income: return AppLanguage.english.copy.income
        }
    }

    var accentAmountPrefix: String {
        switch self {
        case .expense: return "-"
        case .income: return "+"
        }
    }
}

struct HomeParserPreview: Equatable {
    let transactionTitle: String
    let categoryTitle: String
    let amountText: String
    let currencyCode: String
    let noteText: String
}

struct SuggestedCategoryDraft: Equatable {
    let name: String
    let icon: String
    let colorHex: String
}

private enum PreviewRefreshSource {
    case textInput
    case directionSelection
    case stateReload
}

final class HomeViewModel: ObservableObject {
    let dailyEntryGoal = 5

    @Published var transactions: [Transaction] = []
    @Published var latestTransactions: [Transaction] = []
    @Published var todaySummary = DailySummary(date: Date())
    @Published var streak = Streak()
    @Published var previewTransaction: Transaction?
    @Published var feedbackMessage: String = ""
    @Published var suggestedCategoryDraft: SuggestedCategoryDraft?
    @Published var rawInput: String = "" {
        didSet {
            guard oldValue != rawInput else { return }
            if rawInput.count > Transaction.maxRawInputLength {
                rawInput = String(rawInput.prefix(Transaction.maxRawInputLength))
            }

            if rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               oldValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                hasManualCategoryOverride = false
                selectedCategoryID = nil
            }
            schedulePreviewRefresh(source: .textInput, debounceNanoseconds: 120_000_000)
        }
    }
    @Published var selectedType: TransactionType = .expense {
        didSet {
            let mappedKind = quickKind(for: selectedType)
            guard selectedKind != mappedKind else { return }
            selectedKind = mappedKind
            hasManualCategoryOverride = false
            guard isApplyingParserSuggestedType == false else { return }
            schedulePreviewRefresh(source: .directionSelection)
        }
    }

    @Published var insightText: String
    var inputText: String {
        get { rawInput }
        set {
            guard rawInput != newValue else { return }
            rawInput = newValue
        }
    }
    @Published var selectedKind: QuickTransactionKind = .expense {
        didSet {
            let mappedType = transactionType(for: selectedKind)
            guard selectedType != mappedType else { return }
            selectedType = mappedType
            hasManualCategoryOverride = false
            guard isApplyingParserSuggestedType == false else { return }
            schedulePreviewRefresh(source: .directionSelection)
        }
    }
    @Published var selectedCurrency: String
    @Published var selectedAccountID: String = Account.mainID {
        didSet {
            guard oldValue != selectedAccountID else { return }
            schedulePreviewRefresh(source: .stateReload)
        }
    }
    @Published var selectedCategoryID: UUID?
    @Published var selectedTransactionDate = Date() {
        didSet {
            guard oldValue != selectedTransactionDate else { return }
            schedulePreviewRefresh(source: .stateReload)
        }
    }
    @Published var hasCustomTransactionDate = false
    @Published var isRecentCategoriesExpanded = false
    @Published private(set) var hasManualCategoryOverride = false
    @Published private(set) var availableCurrencies: [String]
    @Published private(set) var recentCategories: [Category] = []

    private let repository: TransactionRepository
    private let store: TransactionStore
    private let appSettingsRepository: AppSettingsRepository
    private let categoryAliasRepository: CategoryAliasRepository
    private let userCreatedAt: Date
    private var allCategories: [Category]
    private let parser = TransactionParser()
    private var cancellables: Set<AnyCancellable> = []
    private var parserMatchedCategoryID: UUID?
    private var currentAliasCandidates: [String] = []
    private var learnedAliases: [CategoryAlias]
    private var isApplyingParserSuggestedType = false
    private var isApplyingParserSuggestedCurrency = false
    private var previewRefreshTask: Task<Void, Never>?
    private var previewRefreshRevision: UInt64 = 0
    private var previewInput: String?

    init(container: DependencyContainer) {
        let user = container.userProfileRepository.get()
        self.repository = container.transactionRepository
        self.store = container.transactionStore
        self.appSettingsRepository = container.appSettingsRepository
        self.categoryAliasRepository = container.categoryAliasRepository
        self.userCreatedAt = user.createdAt
        self.allCategories = container.transactionStore.categories
        self.insightText = container.localStore.motivationalMessage
        self.selectedCurrency = user.baseCurrency
        self.availableCurrencies = container.appSettingsRepository.get().activeCurrencies
        self.selectedCategoryID = container.transactionStore.categories.first?.id
        self.learnedAliases = container.categoryAliasRepository.getAll()

        store.$transactions
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.load()
            }
            .store(in: &cancellables)

        store.$categories
            .receive(on: RunLoop.main)
            .sink { [weak self] categories in
                self?.allCategories = categories
                self?.load()
            }
            .store(in: &cancellables)

        load()
    }

    var characterReply: String {
        feedbackMessage.isEmpty ? insightText : feedbackMessage
    }

    var igguDailyMessage: String {
        currentCopy.igguDailyMessage(
            dayNumber: appDayNumber(),
            totalTransactions: transactions.count,
            todayEntriesCount: todayEntriesCount,
            isRecoveringAfterSkippedDay: isRecoveringAfterSkippedDay
        )
    }

    var isQuickGestureTutorialActive: Bool {
        appDayNumber() == 11 && todayEntriesCount > 0
    }

    var canSave: Bool {
        previewTransaction != nil
            && (suggestedCategoryDraft == nil || hasManualCategoryOverride)
    }

    var streakCount: Int {
        streak.currentCount
    }

    var todayEntriesCount: Int {
        todaySummary.transactionsCount
    }

    var remainingEntriesToGoal: Int {
        max(dailyEntryGoal - todayEntriesCount, 0)
    }

    var hasTransactionsToday: Bool {
        todayEntriesCount > 0
    }

    var earnedToday: Bool {
        streak.isEarnedToday
    }

    var primaryCTAKey: String {
        if hasTransactionsToday {
            return earnedToday ? "Keep going today" : "Add today and keep streak"
        }

        return "Tap to add your first entry"
    }

    var secondaryHintKey: String {
        if hasTransactionsToday {
            return earnedToday ? "You already earned today" : "One more entry secures today"
        }

        return "Track the first move today"
    }

    var dropdownCategoriesForSelectedKind: [Category] {
        allCategories
    }

    var quickCategoriesForSelectedKind: [Category] {
        let recent = recentCategories
        let fallback = allCategories.filter { category in
            recent.contains(where: { $0.id == category.id }) == false
        }

        return Array((recent + fallback).prefix(3))
    }

    var overflowCategoriesForSelectedKind: [Category] {
        let quickIDs = Set(quickCategoriesForSelectedKind.map(\.id))
        return allCategories.filter { quickIDs.contains($0.id) == false }
    }

    var selectedCategory: Category? {
        allCategories.first(where: { $0.id == selectedCategoryID })
    }

    var parserPreview: HomeParserPreview? {
        guard let previewTransaction else {
            return nil
        }

        return HomeParserPreview(
            transactionTitle: currentCopy.transactionKind(previewTransaction.type == .income ? .income : .expense),
            categoryTitle: previewTransaction.category.name,
            amountText: decimalText(previewTransaction.amount),
            currencyCode: previewTransaction.currencyCode,
            noteText: previewTransaction.note
        )
    }

    func load() {
        transactions = store.transactions.filter { $0.deletedAt == nil }
        latestTransactions = Array(transactions.prefix(5))
        todaySummary = store.todaySummary()
        streak = store.streak()
        recentCategories = makeRecentCategories(from: transactions)
        syncAvailableCurrencies(
            with: appSettingsRepository.get().activeCurrencies,
            preferredCurrency: selectedCurrency
        )

        if selectedCategoryID == nil {
            selectedCategoryID = recentCategories.first?.id ?? allCategories.first?.id
        }

        schedulePreviewRefresh(source: .stateReload)
    }

    @discardableResult
    func addTransaction() -> Transaction? {
        guard let transaction = previewTransaction else {
            insightText = currentCopy.typeAmountFirstMessage
            return nil
        }
        guard previewInput == rawInput else {
            insightText = currentCopy.typeAmountFirstMessage
            return nil
        }

        let savedTransaction = Transaction(
            type: transaction.type,
            amount: transaction.amount,
            currencyCode: transaction.currencyCode,
            accountID: selectedAccountID,
            category: transaction.category,
            note: transaction.note,
            createdAt: transaction.createdAt
        )

        guard let persistedTransaction = store.add(savedTransaction) else {
            insightText = currentCopy.typeAmountFirstMessage
            return nil
        }
        learnAliasIfNeeded(for: persistedTransaction)
        pushRecentCategory(persistedTransaction.category)
        selectedCategoryID = persistedTransaction.category.id
        let updatedTodayCount = todayEntriesCount + 1
        feedbackMessage = feedbackMessage(for: updatedTodayCount)
        insightText = feedbackMessage
        inputText = ""
        previewTransaction = nil
        previewInput = nil
        suggestedCategoryDraft = nil
        parserMatchedCategoryID = nil
        currentAliasCandidates = []
        hasManualCategoryOverride = false
        selectedTransactionDate = Date()
        hasCustomTransactionDate = false
        isRecentCategoriesExpanded = false
        return persistedTransaction
    }

    func selectKindAndContinue(_ kind: QuickTransactionKind) {
        selectedKind = kind
    }

    func saveQuickTransaction(as kind: QuickTransactionKind) {
        selectedKind = kind
        schedulePreviewRefresh(source: .directionSelection)
    }

    func saveQuickTransaction() {
        schedulePreviewRefresh(source: .stateReload)
    }

    @discardableResult
    func confirmPreview() -> Transaction? {
        addTransaction()
    }

    func selectCategory(_ category: Category) {
        selectedCategoryID = category.id
        hasManualCategoryOverride = true
        suggestedCategoryDraft = nil
        isRecentCategoriesExpanded = false
        schedulePreviewRefresh(source: .stateReload)
    }

    func addSuggestedCategory() {
        guard let suggestedCategoryDraft else { return }

        store.addCategory(
            Category(
                name: suggestedCategoryDraft.name,
                icon: suggestedCategoryDraft.icon,
                colorHex: suggestedCategoryDraft.colorHex
            )
        )

        if let newCategory = store.categories.first(where: { $0.name == suggestedCategoryDraft.name }) {
            selectedCategoryID = newCategory.id
            hasManualCategoryOverride = true
        }

        schedulePreviewRefresh(source: .stateReload)
    }

    func addAndSelectCategory(name: String, icon: String, colorHex: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedName.isEmpty == false else { return }

        if let existingCategory = allCategories.first(where: { normalizedCategoryName($0.name) == normalizedCategoryName(trimmedName) }) {
            selectCategory(existingCategory)
            return
        }
        guard allCategories.count < Category.maxCategories else { return }

        let category = Category(name: trimmedName, icon: icon, colorHex: colorHex)
        store.addCategory(category)
        selectedCategoryID = category.id
        hasManualCategoryOverride = true
        isRecentCategoriesExpanded = false

        let alias = CategoryAlias(phrase: trimmedName, categoryID: category.id)
        if learnedAliases.count < CategoryAlias.maxAliases {
            categoryAliasRepository.save(alias)
            learnedAliases.append(alias)
        }
        schedulePreviewRefresh(source: .stateReload)
    }

    func setCurrency(_ currency: String) {
        selectedCurrency = currency
    }

    func selectAccount(_ account: Account) {
        selectedAccountID = account.id
    }

    func syncActiveAccounts(_ accounts: [Account]) {
        guard accounts.isEmpty == false else {
            selectedAccountID = Account.mainID
            return
        }

        if accounts.contains(where: { $0.id == selectedAccountID }) == false {
            selectedAccountID = accounts[0].id
        }
    }

    func setTransactionDate(_ date: Date) {
        selectedTransactionDate = min(date, Date())
        hasCustomTransactionDate = true
    }

    func resetTransactionDate() {
        selectedTransactionDate = Date()
        hasCustomTransactionDate = false
    }

    func syncAvailableCurrencies(with currencies: [String], preferredCurrency: String) {
        let normalizedCurrencies = currencies.isEmpty ? [preferredCurrency] : currencies
        availableCurrencies = normalizedCurrencies

        if normalizedCurrencies.contains(selectedCurrency) {
            return
        }

        if normalizedCurrencies.contains(preferredCurrency) {
            selectedCurrency = preferredCurrency
        } else if let firstCurrency = normalizedCurrencies.first {
            selectedCurrency = firstCurrency
        }
    }

    func dismissComposer() {
        isRecentCategoriesExpanded = false
    }

    private func pushRecentCategory(_ category: Category) {
        recentCategories.removeAll { $0.id == category.id }
        recentCategories.insert(category, at: 0)
        recentCategories = Array(recentCategories.prefix(6))
    }

    private func makeRecentCategories(from transactions: [Transaction]) -> [Category] {
        var orderedCategories: [Category] = []

        for transaction in transactions {
            guard orderedCategories.contains(where: { $0.id == transaction.category.id }) == false else { continue }
            orderedCategories.append(transaction.category)
        }

        return Array(orderedCategories.prefix(6))
    }

    private func schedulePreviewRefresh(
        source: PreviewRefreshSource,
        debounceNanoseconds: UInt64 = 0
    ) {
        previewRefreshTask?.cancel()
        previewRefreshRevision &+= 1
        previewInput = nil
        let revision = previewRefreshRevision

        let input = inputText
        let selectedType = selectedType
        let selectedCurrency = selectedCurrency
        let categories = allCategories
        let learnedAliases = learnedAliases
        let availableCurrencies = availableCurrencies

        previewRefreshTask = Task(priority: .userInitiated) { [weak self] in
            if debounceNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: debounceNanoseconds)
            }

            guard Task.isCancelled == false else { return }

            let trimmedInput = input.trimmingCharacters(in: .whitespacesAndNewlines)
            let parsingResult = trimmedInput.isEmpty
                ? nil
                : self?.parser.parse(
                    input: trimmedInput,
                    type: selectedType,
                    categories: categories,
                    learnedAliases: learnedAliases
                )

            await MainActor.run { [weak self] in
                self?.applyPreviewRefresh(
                    parsingResult: parsingResult,
                    source: source,
                    revision: revision,
                    input: input,
                    selectedType: selectedType,
                    selectedCurrency: selectedCurrency,
                    availableCurrencies: availableCurrencies
                )
            }
        }
    }

    private func applyPreviewRefresh(
        parsingResult: TransactionParsingResult?,
        source: PreviewRefreshSource,
        revision: UInt64,
        input: String,
        selectedType: TransactionType,
        selectedCurrency: String,
        availableCurrencies: [String]
    ) {
        guard previewRefreshRevision == revision, rawInput == input else { return }

        guard let parsingResult else {
            previewTransaction = nil
            previewInput = nil
            suggestedCategoryDraft = nil
            parserMatchedCategoryID = nil
            currentAliasCandidates = []
            return
        }

        if source == .textInput, parsingResult.type != selectedType {
            applyParserSuggestedType(parsingResult.type)
        }

        let effectiveCurrencyCode: String
        if source == .textInput,
           let detectedCurrencyCode = parsingResult.detectedCurrencyCode,
           availableCurrencies.contains(detectedCurrencyCode) {
            applyParserSuggestedCurrency(detectedCurrencyCode)
            effectiveCurrencyCode = detectedCurrencyCode
        } else {
            effectiveCurrencyCode = selectedCurrency
        }

        let resolvedCategory: Category?
        if hasManualCategoryOverride, let selectedCategory {
            resolvedCategory = selectedCategory
        } else {
            resolvedCategory = parsingResult.matchedCategory
            selectedCategoryID = parsingResult.matchedCategory?.id
        }

        parserMatchedCategoryID = parsingResult.matchedCategory?.id
        currentAliasCandidates = parsingResult.learnedAliasCandidates
        if hasManualCategoryOverride, resolvedCategory != nil {
            suggestedCategoryDraft = nil
        } else {
            suggestedCategoryDraft = parsingResult.suggestedCategory.map {
                SuggestedCategoryDraft(name: $0.name, icon: $0.icon, colorHex: $0.colorHex)
            }
        }

        guard let previewCategory = resolvedCategory ?? parsingResult.suggestedCategory else {
            previewTransaction = nil
            previewInput = nil
            return
        }

        let effectiveType: TransactionType
        switch source {
        case .textInput, .stateReload:
            effectiveType = parsingResult.type
        case .directionSelection:
            effectiveType = selectedType
        }

        previewTransaction = Transaction(
            type: effectiveType,
            amount: parsingResult.amount,
            currencyCode: effectiveCurrencyCode,
            accountID: selectedAccountID,
            category: previewCategory,
            note: parsingResult.note,
            createdAt: min(selectedTransactionDate, Date())
        )
        previewInput = input
    }

    private func applyParserSuggestedType(_ type: TransactionType) {
        guard selectedType != type else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.selectedType != type else { return }
            self.isApplyingParserSuggestedType = true
            self.selectedType = type
            self.selectedKind = self.quickKind(for: type)
            self.isApplyingParserSuggestedType = false
        }
    }

    private func applyParserSuggestedCurrency(_ currencyCode: String) {
        guard selectedCurrency != currencyCode, isApplyingParserSuggestedCurrency == false else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self, self.selectedCurrency != currencyCode else { return }
            self.isApplyingParserSuggestedCurrency = true
            self.selectedCurrency = currencyCode
            self.isApplyingParserSuggestedCurrency = false
        }
    }

    private func learnAliasIfNeeded(for transaction: Transaction) {
        guard parserMatchedCategoryID != transaction.category.id else { return }

        for aliasCandidate in currentAliasCandidates where aliasCandidate.isEmpty == false {
            let normalizedCandidate = aliasCandidate.normalizedAliasPhrase()
            guard learnedAliases.contains(where: { $0.phrase.normalizedAliasPhrase() == normalizedCandidate }) == false else {
                continue
            }

            let alias = CategoryAlias(
                phrase: aliasCandidate,
                categoryID: transaction.category.id
            )
            guard learnedAliases.count < CategoryAlias.maxAliases else { return }
            categoryAliasRepository.save(alias)
            learnedAliases.append(alias)
        }
    }

    private func feedbackMessage(for todayCount: Int) -> String {
        currentCopy.homeFeedbackMessage(
            todayCount: todayCount,
            earnedToday: earnedToday,
            streakCount: streak.currentCount
        )
    }

    private func transactionType(for kind: QuickTransactionKind) -> TransactionType {
        kind == .expense ? .expense : .income
    }

    private func quickKind(for type: TransactionType) -> QuickTransactionKind {
        type == .expense ? .expense : .income
    }

    private func decimalText(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }

    private func normalizedCategoryName(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private var igguDailyState: IgguDailyState {
        switch todayEntriesCount {
        case 0:
            return .none
        case 1:
            return .first
        case 2...4:
            return .few
        default:
            return .many
        }
    }

    private var isRecoveringAfterSkippedDay: Bool {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let activeDaysBeforeToday = Set(
            transactions
                .map { calendar.startOfDay(for: $0.createdAt) }
                .filter { $0 < today }
        )

        guard let lastActiveDayBeforeToday = activeDaysBeforeToday.max() else {
            return false
        }

        let daysSinceLastActiveDay = calendar.dateComponents(
            [.day],
            from: lastActiveDayBeforeToday,
            to: today
        ).day ?? 0

        guard daysSinceLastActiveDay >= 2 else {
            return false
        }

        if todayEntriesCount == 0 {
            return streak.currentCount == 0
        }

        return todayEntriesCount == 1 && streak.currentCount == 1
    }

    private func appDayNumber(today: Date = Date()) -> Int {
        let calendar = Calendar.current
        let startDay = calendar.startOfDay(for: userCreatedAt)
        let currentDay = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: startDay, to: currentDay).day ?? 0
        return max(days + 1, 1)
    }

    private var currentCopy: AppCopy {
        AppLanguage.make(rawValue: appSettingsRepository.get().appLanguageRawValue).copy
    }
}

private enum IgguDailyState {
    case none
    case first
    case few
    case many
}
