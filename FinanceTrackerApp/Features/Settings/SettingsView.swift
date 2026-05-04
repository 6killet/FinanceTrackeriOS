import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.openURL) private var openURL
    @StateObject private var viewModel: SettingsViewModel
    @State private var categoryDraft: CategoryDraft?
    @State private var timezoneSearchText = ""
    @State private var mainCurrencySearchText = ""
    @State private var activeCurrencySearchText = ""
    @State private var languageSearchText = ""
    @State private var isDebugStatsPresented = false

    init(viewModel: SettingsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            List {
                Section(environment.copy.categories) {
                    ForEach(environment.container.transactionStore.categories) { category in
                        Button {
                            categoryDraft = CategoryDraft(category: category)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: category.icon)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Color(hex: category.colorHex))
                                    .frame(width: 30, height: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color.white.opacity(0.62))
                                    )

                                Text(environment.copy.localizedCategoryName(category.name))
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.primary)

                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                environment.deleteCategory(id: category.id)
                            } label: {
                                Label(environment.copy.deleteAction, systemImage: "trash")
                            }
                        }
                    }

                    Button {
                        categoryDraft = CategoryDraft()
                    } label: {
                        Label(environment.copy.addCategory, systemImage: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(AppPalette.teal)
                    }
                }

                Section(environment.copy.languageSettingsTitle) {
                    NavigationLink {
                        languageList
                    } label: {
                        HStack {
                            Text(environment.copy.languageSettingsTitle)
                                .font(.body.weight(.semibold))

                            Spacer()

                            Text(environment.appLanguage.title)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section(environment.copy.theme) {
                    Picker(environment.copy.theme, selection: themeBinding) {
                        Text(environment.copy.systemTheme).tag(AppThemeMode.system)
                        Text(environment.copy.lightTheme).tag(AppThemeMode.light)
                        Text(environment.copy.darkTheme).tag(AppThemeMode.dark)
                    }
                    .pickerStyle(.segmented)
                }

                Section(environment.copy.mainCurrency) {
                    NavigationLink {
                        mainCurrencyList
                    } label: {
                        HStack {
                            Text(environment.copy.mainCurrency)
                                .font(.body.weight(.semibold))

                            Spacer()

                            Text(environment.userProfile.baseCurrency)
                                .foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink {
                        activeCurrenciesList
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(environment.copy.activeCurrencies)
                                    .font(.body.weight(.semibold))

                                Text(environment.copy.activeCurrenciesHint)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text("\(environment.activeCurrencies.count)/\(SettingsViewModel.maxActiveCurrencies)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section(environment.copy.reminders) {
                    Toggle(environment.copy.reminders, isOn: remindersBinding)
                        .tint(AppPalette.teal)
                }

                Section(environment.copy.quickInput) {
                    Toggle(isOn: keepsCategoryPickerExpandedBinding) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(environment.copy.keepCategoryPickerExpanded)
                                .font(.body.weight(.semibold))

                            Text(environment.copy.keepCategoryPickerExpandedHint)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(AppPalette.teal)
                }

                Section(environment.copy.timezone) {
                    NavigationLink {
                        timezoneList
                    } label: {
                        HStack {
                            Text(environment.copy.timezone)
                                .font(.body.weight(.semibold))

                            Spacer()

                            Text(environment.userProfile.timezoneIdentifier)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }

                Section(environment.copy.onboardingSection) {
                    Button {
                        environment.resetOnboardingProgress()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(AppPalette.teal)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(environment.copy.replayOnboarding)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.primary)

                                Text(environment.copy.replayOnboardingHint)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }

                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(environment.copy.exchangeRateCreditsBody)
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Link(destination: URL(string: "https://www.exchangerate-api.com")!) {
                            Text(environment.copy.exchangeRateCreditsLinkLabel)
                                .font(.footnote.weight(.semibold))
                        }

                        Link(destination: URL(string: "https://www.exchangerate-api.com/terms")!) {
                            Text(environment.copy.exchangeRateCreditsTermsLabel)
                                .font(.footnote)
                        }

                        Link(destination: URL(string: "https://docs.cdp.coinbase.com/coinbase-app/track-apis/exchange-rates")!) {
                            Text(environment.copy.coinbaseCreditsLinkLabel)
                                .font(.footnote)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text(environment.copy.exchangeRateCreditsTitle)
                }

            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(environment.copy.settings)
                        .font(.headline)
                        .onLongPressGesture(minimumDuration: 5) {
                            isDebugStatsPresented = true
                        }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Color.clear
                    .frame(height: 118)
            }
            .navigationDestination(isPresented: $isDebugStatsPresented) {
                DebugStatsView()
                    .environmentObject(environment)
            }
            .sheet(item: $categoryDraft) { draft in
                CategoryEditorSheet(
                    copy: environment.copy,
                    icons: viewModel.categoryIcons,
                    colorHexes: viewModel.categoryColors,
                    draft: draft,
                    existingCategories: environment.container.transactionStore.categories
                ) { updatedDraft in
                    let trimmedName = updatedDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard trimmedName.isEmpty == false else { return }

                    if let existingID = updatedDraft.existingID {
                        environment.updateCategory(
                            id: existingID,
                            name: trimmedName,
                            icon: updatedDraft.icon,
                            colorHex: updatedDraft.colorHex
                        )
                    } else {
                        environment.addCategory(
                            name: trimmedName,
                            icon: updatedDraft.icon,
                            colorHex: updatedDraft.colorHex
                        )
                    }

                    categoryDraft = nil
                }
            }
            .alert(item: $environment.notificationPermissionPrompt) { prompt in
                Alert(
                    title: Text(prompt.title),
                    message: Text(prompt.message),
                    primaryButton: .default(Text(prompt.actionTitle)) {
                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                            openURL(settingsURL)
                        }
                        environment.dismissNotificationPermissionPrompt()
                    },
                    secondaryButton: .cancel(Text(environment.copy.cancel)) {
                        environment.dismissNotificationPermissionPrompt()
                    }
                )
            }
        }
    }

    private var timezoneList: some View {
        List(filteredTimezones, id: \.self) { timezoneIdentifier in
            Button {
                environment.applyTimezoneIdentifier(timezoneIdentifier)
            } label: {
                HStack {
                    Text(timezoneIdentifier)
                        .foregroundStyle(Color.primary)

                    Spacer()

                    if timezoneIdentifier == environment.userProfile.timezoneIdentifier {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppPalette.teal)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .navigationTitle(environment.copy.selectTimezone)
        .searchable(text: $timezoneSearchText)
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            TapGesture().onEnded {
                dismissKeyboard()
            }
        )
        .safeAreaInset(edge: .bottom) {
            settingsFooterSpacer
        }
    }

    private var mainCurrencyList: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)

                    TextField(environment.copy.mainCurrency, text: $mainCurrencySearchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.vertical, 6)
            }

            Section {
                ForEach(filteredSupportedCurrencies) { currency in
                    Button {
                        environment.applyBaseCurrency(currency.code)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(currency.code)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.primary)

                                Text(currency.name)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if currency.code == environment.userProfile.baseCurrency {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(AppPalette.teal)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(environment.copy.mainCurrency)
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            TapGesture().onEnded {
                dismissKeyboard()
            }
        )
        .safeAreaInset(edge: .bottom) {
            settingsFooterSpacer
        }
    }

    private var languageList: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)

                    TextField(environment.copy.languageSettingsTitle, text: $languageSearchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.vertical, 6)
            }

            Section {
                ForEach(filteredLanguages) { language in
                    Button {
                        environment.applyLanguage(language)
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(language.title)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.primary)

                                Text(language.nativeSubtitle)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if language == environment.appLanguage {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(AppPalette.teal)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(environment.copy.languageSettingsTitle)
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            TapGesture().onEnded {
                dismissKeyboard()
            }
        )
        .safeAreaInset(edge: .bottom) {
            settingsFooterSpacer
        }
    }

    private var activeCurrenciesList: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)

                    TextField(environment.copy.activeCurrencies, text: $activeCurrencySearchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.vertical, 6)
            }

            Section {
                Text(environment.copy.activeCurrenciesLimitHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if filteredSelectedCurrencies.isEmpty == false {
                Section(environment.copy.activeCurrencies) {
                    ForEach(filteredSelectedCurrencies) { currency in
                        activeCurrencyRow(currency)
                    }
                }
            }

            if filteredInactiveCurrencies.isEmpty == false {
                Section(environment.copy.currency) {
                    ForEach(filteredInactiveCurrencies) { currency in
                        activeCurrencyRow(currency)
                    }
                }
            }
        }
        .navigationTitle(environment.copy.activeCurrencies)
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            TapGesture().onEnded {
                dismissKeyboard()
            }
        )
        .safeAreaInset(edge: .bottom) {
            settingsFooterSpacer
        }
    }

    private var filteredTimezones: [String] {
        let trimmedSearch = timezoneSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return viewModel.timezones }
        return viewModel.timezones.filter { $0.localizedCaseInsensitiveContains(trimmedSearch) }
    }

    private var filteredSupportedCurrencies: [CurrencyOption] {
        let trimmedSearch = mainCurrencySearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return sortedSupportedCurrencies }
        return sortedSupportedCurrencies.filter { currency in
            currency.code.localizedCaseInsensitiveContains(trimmedSearch)
                || currency.name.localizedCaseInsensitiveContains(trimmedSearch)
        }
    }

    private var filteredLanguages: [AppLanguage] {
        let trimmedSearch = languageSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return sortedLanguages }
        return sortedLanguages.filter { language in
            language.title.localizedCaseInsensitiveContains(trimmedSearch)
                || language.nativeSubtitle.localizedCaseInsensitiveContains(trimmedSearch)
                || language.searchTokens.contains(where: { $0.localizedCaseInsensitiveContains(trimmedSearch) })
        }
    }

    private var filteredSelectedCurrencies: [CurrencyOption] {
        filteredCurrencies(for: activeCurrencySearchText).filter { environment.activeCurrencies.contains($0.code) }
    }

    private var filteredInactiveCurrencies: [CurrencyOption] {
        filteredCurrencies(for: activeCurrencySearchText).filter { environment.activeCurrencies.contains($0.code) == false }
    }

    private var sortedSupportedCurrencies: [CurrencyOption] {
        viewModel.supportedCurrencies
            .map { code in
                CurrencyOption(code: code, name: currencyDisplayName(for: code))
            }
            .sorted {
                if $0.name == $1.name {
                    return $0.code < $1.code
                }

                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
    }

    private var sortedLanguages: [AppLanguage] {
        viewModel.availableLanguages.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
    }

    private func filteredCurrencies(for searchText: String) -> [CurrencyOption] {
        let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return sortedSupportedCurrencies }
        return sortedSupportedCurrencies.filter { currency in
            currency.code.localizedCaseInsensitiveContains(trimmedSearch)
                || currency.name.localizedCaseInsensitiveContains(trimmedSearch)
        }
    }

    private func currencyDisplayName(for code: String) -> String {
        if code.uppercased() == "USDT" {
            return "Tether USD"
        }

        let locale = Locale(identifier: environment.appLanguage.localeIdentifier)
        return locale.localizedString(forCurrencyCode: code) ?? code
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { environment.appLanguage },
            set: { environment.applyLanguage($0) }
        )
    }

    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { environment.userProfile.remindersEnabled },
            set: { environment.applyRemindersEnabled($0) }
        )
    }

    private var keepsCategoryPickerExpandedBinding: Binding<Bool> {
        Binding(
            get: { environment.keepsCategoryPickerExpanded },
            set: { environment.applyKeepsCategoryPickerExpanded($0) }
        )
    }

    private var themeBinding: Binding<AppThemeMode> {
        Binding(
            get: { environment.appThemeMode },
            set: { environment.applyThemeMode($0) }
        )
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private var settingsFooterSpacer: some View {
        Color.clear
            .frame(height: 118)
    }

    @ViewBuilder
    private func activeCurrencyRow(_ currency: CurrencyOption) -> some View {
        let isEnabled = environment.activeCurrencies.contains(currency.code)
        let canEnableMore = environment.activeCurrencies.count < SettingsViewModel.maxActiveCurrencies

        Button {
            guard isEnabled || canEnableMore else { return }
            environment.setCurrencyEnabled(currency.code, isEnabled: isEnabled == false)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(
                        isEnabled
                        ? AppPalette.teal
                        : canEnableMore
                            ? Color.secondary.opacity(0.7)
                            : Color.secondary.opacity(0.35)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(currency.code)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(canEnableMore || isEnabled ? Color.primary : Color.secondary)

                    Text(currency.name)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isEnabled == false && canEnableMore == false)
    }
}

private struct CurrencyOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }
}

private struct CategoryDraft: Identifiable {
    let id = UUID()
    let existingID: UUID?
    var name: String
    var icon: String
    var colorHex: String

    init(
        existingID: UUID? = nil,
        name: String = "",
        icon: String = "square.grid.2x2.fill",
        colorHex: String = "#2A9D8F"
    ) {
        self.existingID = existingID
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
    }

    init(category: Category) {
        self.existingID = category.id
        self.name = category.name
        self.icon = category.icon
        self.colorHex = category.colorHex
    }
}

private struct CategoryEditorSheet: View {
    let copy: AppCopy
    let icons: [String]
    let colorHexes: [String]
    @State var draft: CategoryDraft
    @State private var customColor: Color
    let existingCategories: [Category]
    let onSave: (CategoryDraft) -> Void
    @Environment(\.dismiss) private var dismiss

    init(
        copy: AppCopy,
        icons: [String],
        colorHexes: [String],
        draft: CategoryDraft,
        existingCategories: [Category],
        onSave: @escaping (CategoryDraft) -> Void
    ) {
        self.copy = copy
        self.icons = icons
        self.colorHexes = colorHexes
        self.existingCategories = existingCategories
        self.onSave = onSave
        _draft = State(initialValue: draft)
        _customColor = State(initialValue: Color(hex: draft.colorHex))
    }

    var body: some View {
        NavigationStack {
            List {
                Section(copy.categoryName) {
                    TextField(copy.categoryName, text: $draft.name)
                        .textInputAutocapitalization(.words)

                    if hasDuplicateName {
                        Text(duplicateNameMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppPalette.red)
                    }
                }

                Section(copy.categoryIcon) {
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 12) {
                            ForEach(icons, id: \.self) { icon in
                                Button {
                                    draft.icon = icon
                                } label: {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(Color.white.opacity(draft.icon == icon ? 0.92 : 0.58))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(draft.icon == icon ? Color(hex: draft.colorHex) : Color.clear, lineWidth: 2)
                                            )

                                        Image(systemName: icon)
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundStyle(Color(hex: draft.colorHex))
                                    }
                                    .frame(height: 52)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.trailing, 2)
                    }
                    .frame(maxHeight: 180)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }

                Section(copy.categoryColor) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 12) {
                        ForEach(Array(colorHexes.dropLast()), id: \.self) { colorHex in
                            Button {
                                draft.colorHex = colorHex
                                customColor = Color(hex: colorHex)
                            } label: {
                                Circle()
                                    .fill(Color(hex: colorHex))
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white, lineWidth: draft.colorHex == colorHex ? 3 : 0)
                                    )
                                    .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 3)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                        }

                        ColorPicker("", selection: $customColor, supportsOpacity: false)
                            .labelsHidden()
                            .scaleEffect(1.28)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }
            .navigationTitle(draft.existingID == nil ? copy.addCategory : copy.editCategory)
            .scrollDismissesKeyboard(.immediately)
            .simultaneousGesture(
                TapGesture().onEnded {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
            )
            .onChange(of: customColor) { _, newColor in
                if let hexString = newColor.hexString {
                    draft.colorHex = hexString
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(copy.cancel) {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(copy.saveCategory) {
                        onSave(draft)
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasDuplicateName)
                }
            }
        }
    }

    private var hasDuplicateName: Bool {
        let normalizedDraftName = normalizedCategoryName(draft.name)
        guard normalizedDraftName.isEmpty == false else { return false }

        return existingCategories.contains { category in
            guard category.id != draft.existingID else { return false }
            return normalizedCategoryName(category.name) == normalizedDraftName
        }
    }

    private var duplicateNameMessage: String {
        copy.duplicateCategoryNameMessage
    }

    private func normalizedCategoryName(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        let environment = AppEnvironment.bootstrap()
        SettingsView(viewModel: SettingsViewModel(container: .makePreview(), currentLanguage: environment.appLanguage))
            .environmentObject(environment)
    }
}
