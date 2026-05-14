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
    @State private var isCurrenciesExpanded = false
    @State private var isLanguageExpanded = false
    @State private var isRemindersExpanded = false
    @State private var isTimezoneExpanded = false
    @State private var editingAccountID: String?
    @State private var editingAccountName = ""
    @State private var isCommittingAccountEdit = false
    @State private var backupEmail = ""
    @State private var backupPassword = ""
    @State private var backupAuthMessage: String?
    @State private var isBackupAuthWorking = false
    @State private var accountEmailDraft = ""
    @State private var accountNewPassword = ""
    @State private var accountConfirmPassword = ""
    @State private var accountSettingsMessage: String?
    @State private var isAccountSettingsWorking = false
    @State private var accountAuthMode: AccountAuthMode = .create
    @State private var isDeleteAccountConfirmationPresented = false
    @State private var settingsRoute: SettingsRoute?
    @FocusState private var focusedAccountID: String?

    init(viewModel: SettingsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    accountCard
                }

                Section {
                    settingsStaticBlock(title: environment.copy.categories) {
                        categoriesSettingsContent
                    }
                }

                Section {
                    settingsStaticBlock(title: environment.copy.accounts) {
                        accountsSettingsContent
                    }
                }

                Section {
                    settingsStaticBlock(title: environment.copy.currency) {
                        currenciesSettingsContent
                    }
                }

                Section {
                    settingsStaticBlock(title: environment.copy.languageSettingsTitle) {
                        languageSettingsContent
                    }
                }

                Section {
                    settingsExpandableBlock(
                        title: environment.copy.reminders,
                        isExpanded: $isRemindersExpanded
                    ) {
                        Toggle(environment.copy.reminders, isOn: remindersBinding)
                            .tint(AppPalette.teal)
                            .padding(.vertical, 8)
                    }
                }

                if environment.isQuickEntryAutoOpenAvailable {
                    Section {
                        Toggle(isOn: quickEntryAutoOpenBinding) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(environment.copy.quickEntryAutoOpen)
                                    .font(.body.weight(.semibold))

                                Text(environment.copy.quickEntryAutoOpenHint)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(AppPalette.teal)
                        .padding(.vertical, 6)
                    }
                }

                Section {
                    settingsExpandableBlock(
                        title: environment.copy.timezone,
                        isExpanded: $isTimezoneExpanded
                    ) {
                        timezoneSettingsContent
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
                    Link(destination: Self.privacyPolicyURL) {
                        HStack(spacing: 12) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(AppPalette.teal)

                            Text(environment.copy.privacyPolicy)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.primary)

                            Spacer()

                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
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
            .scrollDismissesKeyboard(.immediately)
            .simultaneousGesture(
                TapGesture().onEnded {
                    dismissKeyboard()
                }
            )
            .onChange(of: focusedAccountID) { oldValue, newValue in
                guard oldValue != nil, newValue == nil, isCommittingAccountEdit == false else { return }
                cancelAccountEditing()
            }
            .navigationDestination(isPresented: $isDebugStatsPresented) {
                DebugStatsView()
                    .environmentObject(environment)
            }
            .navigationDestination(item: $settingsRoute) { route in
                switch route {
                case .account:
                    accountSettingsView
                case .mainCurrency:
                    mainCurrencyList
                case .activeCurrencies:
                    activeCurrenciesList
                case .language:
                    languageList
                case .timezone:
                    timezoneList
                }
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

    private func settingsExpandableBlock<Content: View>(
        title: String,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            Button {
                dismissKeyboard()
                withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
                    isExpanded.wrappedValue.toggle()
                }
            } label: {
                HStack {
                    Text(title)
                        .font(.body.weight(.black))
                        .foregroundStyle(Color.primary)

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(Color.primary)
                        .rotationEffect(.degrees(isExpanded.wrappedValue ? 180 : 0))
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded.wrappedValue {
                Divider()
                    .padding(.top, 10)
                    .padding(.bottom, 8)

                content()
            }
        }
    }

    private func settingsStaticBlock<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.body.weight(.black))
                    .foregroundStyle(Color.primary)

                Spacer()
            }
            .padding(.vertical, 4)

            Divider()
                .padding(.top, 10)
                .padding(.bottom, 8)

            content()
        }
    }

    private var categoriesSettingsContent: some View {
        VStack(spacing: 0) {
            ForEach(environment.container.transactionStore.categories) { category in
                categorySettingsRow(category)
            }

            if environment.canAddCategory {
                Button {
                    categoryDraft = CategoryDraft()
                } label: {
                    Label(environment.copy.addCategory, systemImage: "plus.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppPalette.teal)
                        .padding(.vertical, 8)
                }
            }
        }
    }

    private func categorySettingsRow(_ category: Category) -> some View {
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

            Menu {
                Button {
                    categoryDraft = CategoryDraft(category: category)
                } label: {
                    Label(environment.copy.editAction, systemImage: "pencil")
                }

                Button(role: .destructive) {
                    environment.deleteCategory(id: category.id)
                } label: {
                    Label(environment.copy.deleteAction, systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(Color.primary)
                    .frame(width: 32, height: 32)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.62))
                    )
            }
        }
        .padding(.vertical, 8)
    }

    private var currenciesSettingsContent: some View {
        Group {
            Button {
                settingsRoute = .mainCurrency
            } label: {
                HStack {
                    Text(environment.copy.mainCurrency)
                        .font(.body.weight(.semibold))

                    Spacer()

                    Text(environment.userProfile.baseCurrency)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()

            Button {
                settingsRoute = .activeCurrencies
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
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var accountsSettingsContent: some View {
        VStack(spacing: 0) {
            ForEach(environment.accounts) { account in
                accountSettingsRow(account)

                if account.id != environment.accounts.last?.id {
                    Divider()
                }
            }

            if environment.canAddAccount {
                Divider()

                Button {
                    environment.addAccount()
                } label: {
                    Label(environment.copy.addAccount, systemImage: "plus.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppPalette.teal)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func accountSettingsRow(_ account: Account) -> some View {
        HStack(spacing: 12) {
            Toggle("", isOn: accountEnabledBinding(for: account))
                .labelsHidden()
                .tint(AppPalette.teal)

            VStack(alignment: .leading, spacing: 4) {
                if editingAccountID == account.id {
                    TextField(environment.copy.account, text: accountNameBinding)
                        .font(.body.weight(.semibold))
                        .focused($focusedAccountID, equals: account.id)
                        .submitLabel(.done)
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled()
                        .onSubmit {
                            saveAccountEditing(account)
                        }
                } else {
                    Text(environment.copy.localizedAccountName(account))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                }

                Text(account.isActive ? environment.copy.on : environment.copy.off)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(account.isActive ? AppPalette.teal : .secondary)
            }

            Spacer(minLength: 0)

            if editingAccountID == account.id {
                Button {
                    saveAccountEditing(account)
                } label: {
                    Text(environment.copy.save)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppPalette.orange)
                }
                .buttonStyle(.plain)
            } else {
                Menu {
                    Button {
                        dismissKeyboard()
                        toggleAccountEditing(account)
                    } label: {
                        Label(environment.copy.editAction, systemImage: "pencil")
                    }

                    if environment.canDeleteAccount(account) {
                        Button(role: .destructive) {
                            dismissKeyboard()
                            editingAccountID = nil
                            editingAccountName = ""
                            focusedAccountID = nil
                            environment.deleteAccount(id: account.id)
                        } label: {
                            Label(environment.copy.deleteAction, systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(Color.primary)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.62))
                        )
                }
            }
        }
        .padding(.vertical, 9)
    }

    private func accountEnabledBinding(for account: Account) -> Binding<Bool> {
        Binding(
            get: {
                environment.accounts.first(where: { $0.id == account.id })?.isActive ?? account.isActive
            },
            set: { isEnabled in
                environment.setAccountEnabled(id: account.id, isEnabled: isEnabled)
            }
        )
    }

    private var accountNameBinding: Binding<String> {
        Binding(
            get: {
                editingAccountName
            },
            set: { name in
                editingAccountName = String(name.prefix(Account.maxNameLength))
            }
        )
    }

    private func toggleAccountEditing(_ account: Account) {
        if editingAccountID == account.id {
            saveAccountEditing(account)
        } else {
            editingAccountID = account.id
            editingAccountName = environment.copy.localizedAccountName(account)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                focusedAccountID = account.id
            }
        }
    }

    private func saveAccountEditing(_ account: Account) {
        isCommittingAccountEdit = true
        environment.renameAccount(id: account.id, name: editingAccountName)
        cancelAccountEditing()
        dismissKeyboard()
        DispatchQueue.main.async {
            isCommittingAccountEdit = false
        }
    }

    private func cancelAccountEditing() {
        editingAccountID = nil
        editingAccountName = ""
        focusedAccountID = nil
    }

    private var accountCard: some View {
        Button {
            accountEmailDraft = environment.currentAuthEmail ?? ""
            if environment.isAuthenticated == false {
                accountAuthMode = .create
            }
            accountSettingsMessage = nil
            settingsRoute = .account
        } label: {
            HStack(spacing: 12) {
                Image(systemName: environment.isAuthenticated ? "person.crop.circle.fill" : "person.crop.circle.badge.plus")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(AppPalette.teal)
                    .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 3) {
                    Text(environment.copy.accountSection)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)

                    Text(environment.isAuthenticated ? (environment.currentAuthEmail ?? environment.copy.accountSignedInFallback) : environment.copy.accountLogin)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var languageSettingsContent: some View {
        Button {
            settingsRoute = .language
        } label: {
            HStack {
                Text(environment.copy.languageSettingsTitle)
                    .font(.body.weight(.semibold))

                Spacer()

                Text(environment.appLanguage.title)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var timezoneSettingsContent: some View {
        Button {
            settingsRoute = .timezone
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
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var accountSettingsView: some View {
        List {
            if environment.container.authService == nil {
                Section(environment.copy.accountSection) {
                    Text(environment.copy.accountSupabaseNotConfigured)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else if environment.isAuthenticated {
                Section(environment.copy.accountSection) {
                    keyValueSettingsRow(title: environment.copy.accountEmailPlaceholder, value: environment.currentAuthEmail ?? "-")
                    keyValueSettingsRow(title: environment.copy.accountCreatedLabel, value: formattedAccountCreatedAt)
                    keyValueSettingsRow(title: environment.copy.accountBackupLabel, value: environment.isSyncEnabled ? environment.copy.accountEnabled : environment.copy.accountDisabled)
                }

                Section(environment.copy.accountChangeEmail) {
                    TextField(environment.copy.accountEmailPlaceholder, text: $accountEmailDraft)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button(environment.copy.accountUpdateEmail) {
                        updateAccountEmail()
                    }
                    .disabled(isEmailUpdateDisabled)
                }

                Section(environment.copy.accountChangePassword) {
                    SecureField(environment.copy.accountNewPasswordPlaceholder, text: $accountNewPassword)
                        .textContentType(.newPassword)

                    SecureField(environment.copy.accountConfirmPasswordPlaceholder, text: $accountConfirmPassword)
                        .textContentType(.newPassword)

                    Button(environment.copy.accountUpdatePassword) {
                        updateAccountPassword()
                    }
                    .disabled(isPasswordUpdateDisabled)
                }

                Section(environment.copy.accountSync) {
                    Button(environment.container.transactionSyncService?.isSyncing == true ? environment.copy.accountSyncing : environment.copy.accountSyncNow) {
                        Task {
                            await environment.container.transactionSyncService?.syncTransactions()
                        }
                    }
                    .disabled(environment.container.transactionSyncService?.isSyncing == true)
                }

                Section {
                    Button(environment.copy.accountLogOut) {
                        environment.signOutFromBackup()
                        accountSettingsMessage = nil
                    }

                    Button(environment.copy.accountDeleteAccount, role: .destructive) {
                        isDeleteAccountConfirmationPresented = true
                    }
                }
            } else {
                Section(environment.copy.accountSection) {
                    Picker("Mode", selection: $accountAuthMode) {
                        Text(environment.copy.accountCreate).tag(AccountAuthMode.create)
                        Text(environment.copy.accountLogin).tag(AccountAuthMode.login)
                    }
                    .pickerStyle(.segmented)

                    Text(accountAuthMode == .login ? environment.copy.accountLoginHint : environment.copy.accountCreateHint)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AppPalette.teal.opacity(0.12))
                        )

                    TextField(environment.copy.accountEmailPlaceholder, text: $backupEmail)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField(environment.copy.accountPasswordPlaceholder, text: $backupPassword)
                        .textContentType(accountAuthMode == .login ? .password : .newPassword)

                    if accountAuthMode == .create {
                        SecureField(environment.copy.accountConfirmPasswordPlaceholder, text: $accountConfirmPassword)
                            .textContentType(.newPassword)

                        if backupPassword.isEmpty == false, backupPassword.count < 6 {
                            Text(environment.copy.accountPasswordMinLengthHint)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(accountAuthMode == .login ? environment.copy.accountLogin : environment.copy.accountCreateAccount) {
                        authenticateForAccount(isSignUp: accountAuthMode == .create)
                    }
                    .disabled(isAccountAuthActionDisabled)
                }
            }

            if let message = accountSettingsMessage ?? backupAuthMessage {
                Section {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(environment.copy.accountSection)
        .safeAreaInset(edge: .bottom) {
            Color.clear
                .frame(height: 118)
        }
        .scrollDismissesKeyboard(.immediately)
        .simultaneousGesture(
            TapGesture().onEnded {
                dismissKeyboard()
            }
        )
        .onAppear {
            accountEmailDraft = environment.currentAuthEmail ?? ""
        }
        .alert(environment.copy.accountDeletePromptTitle, isPresented: $isDeleteAccountConfirmationPresented) {
            Button(environment.copy.cancel, role: .cancel) {}
            Button(environment.copy.accountDeleteAccount, role: .destructive) {
                deleteAccount()
            }
        } message: {
            Text(environment.copy.accountDeletePromptMessage)
        }
    }

    private var isAccountAuthActionDisabled: Bool {
        isBackupAuthWorking
            || backupEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || backupPassword.isEmpty
            || (accountAuthMode == .create && backupPassword.count < 6)
            || (accountAuthMode == .create && backupPassword != accountConfirmPassword)
    }

    private var isEmailUpdateDisabled: Bool {
        isAccountSettingsWorking
            || accountEmailDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || accountEmailDraft.trimmingCharacters(in: .whitespacesAndNewlines) == environment.currentAuthEmail
    }

    private var isPasswordUpdateDisabled: Bool {
        isAccountSettingsWorking
            || accountNewPassword.count < 6
            || accountNewPassword != accountConfirmPassword
    }

    private var formattedAccountCreatedAt: String {
        guard let createdAt = environment.currentAuthCreatedAt else { return "-" }
        return Self.accountDateFormatter.string(from: createdAt)
    }

    private func keyValueSettingsRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private func authenticateForAccount(isSignUp: Bool) {
        let email = backupEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        let password = backupPassword
        backupAuthMessage = nil
        accountSettingsMessage = nil
        isBackupAuthWorking = true

        Task {
            let didAuthenticate: Bool
            if isSignUp {
                didAuthenticate = await environment.signUpForBackup(email: email, password: password)
            } else {
                didAuthenticate = await environment.signInForBackup(email: email, password: password)
            }

            backupPassword = ""
            accountConfirmPassword = ""
            isBackupAuthWorking = false
            accountEmailDraft = environment.currentAuthEmail ?? email
            backupAuthMessage = didAuthenticate
                ? environment.copy.accountReadyMessage
                : environment.lastAuthErrorMessage ?? (isSignUp ? environment.copy.accountCreateFailedFallback : environment.copy.accountLoginFailedFallback)
        }
    }

    private func updateAccountEmail() {
        let email = accountEmailDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        accountSettingsMessage = nil
        isAccountSettingsWorking = true

        Task {
            let didUpdate = await environment.updateBackupEmail(email)
            isAccountSettingsWorking = false
            accountSettingsMessage = didUpdate ? environment.copy.accountEmailUpdateRequested : environment.copy.accountEmailUpdateFailed
        }
    }

    private func updateAccountPassword() {
        let password = accountNewPassword
        accountSettingsMessage = nil
        isAccountSettingsWorking = true

        Task {
            let didUpdate = await environment.updateBackupPassword(password)
            accountNewPassword = ""
            accountConfirmPassword = ""
            isAccountSettingsWorking = false
            accountSettingsMessage = didUpdate ? environment.copy.accountPasswordUpdated : environment.copy.accountPasswordUpdateFailed
        }
    }

    private func deleteAccount() {
        accountSettingsMessage = nil
        isAccountSettingsWorking = true

        Task {
            let didDelete = await environment.deleteBackupAccount()
            isAccountSettingsWorking = false
            accountSettingsMessage = didDelete ? nil : environment.copy.accountDeleteFailed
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

    private var quickEntryAutoOpenBinding: Binding<Bool> {
        Binding(
            get: { environment.quickEntryAutoOpenEnabled },
            set: { environment.applyQuickEntryAutoOpenEnabled($0) }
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

    private static let accountDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    private static let privacyPolicyURL = URL(string: "https://hickory-verdict-072.notion.site/Privacy-Policy-Iggu-36080ae6d9f180608e64e86872aa97da")!
}

private enum AccountAuthMode: Hashable {
    case login
    case create
}

private enum SettingsRoute: Hashable, Identifiable {
    case account
    case mainCurrency
    case activeCurrencies
    case language
    case timezone

    var id: Self { self }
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
                    TextField(copy.categoryName, text: categoryNameBinding)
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
                        dismissKeyboard()
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(copy.saveCategory) {
                        dismissKeyboard()
                        onSave(draft)
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasDuplicateName)
                }
            }
        }
    }

    private var categoryNameBinding: Binding<String> {
        Binding(
            get: { draft.name },
            set: { draft.name = String($0.prefix(Category.maxNameLength)) }
        )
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

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        let environment = AppEnvironment.bootstrap()
        SettingsView(viewModel: SettingsViewModel(container: .makePreview(), currentLanguage: environment.appLanguage))
            .environmentObject(environment)
    }
}
