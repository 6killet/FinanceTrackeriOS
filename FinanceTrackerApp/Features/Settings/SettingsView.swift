import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.openURL) private var openURL
    @StateObject private var viewModel: SettingsViewModel
    @State private var categoryDraft: CategoryDraft?
    @State private var timezoneSearchText = ""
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
                    Picker(environment.copy.languageSettingsTitle, selection: languageBinding) {
                        ForEach(viewModel.availableLanguages) { language in
                            Text(language.title).tag(language)
                        }
                    }
                }

                Section(environment.copy.mainCurrency) {
                    Picker(environment.copy.mainCurrency, selection: currencyBinding) {
                        ForEach(environment.activeCurrencies, id: \.self) { currency in
                            Text(currency).tag(currency)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(environment.copy.activeCurrenciesHint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        ForEach(viewModel.supportedCurrencies, id: \.self) { currency in
                            Button {
                                let isEnabled = environment.activeCurrencies.contains(currency)
                                environment.setCurrencyEnabled(currency, isEnabled: !isEnabled)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: environment.activeCurrencies.contains(currency) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(
                                            environment.activeCurrencies.contains(currency)
                                            ? AppPalette.teal
                                            : Color.secondary.opacity(0.7)
                                        )

                                    Text(currency)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color.primary)

                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section(environment.copy.reminders) {
                    Toggle(environment.copy.reminders, isOn: remindersBinding)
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
    }

    private var filteredTimezones: [String] {
        let trimmedSearch = timezoneSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSearch.isEmpty == false else { return viewModel.timezones }
        return viewModel.timezones.filter { $0.localizedCaseInsensitiveContains(trimmedSearch) }
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { environment.appLanguage },
            set: { environment.applyLanguage($0) }
        )
    }

    private var currencyBinding: Binding<String> {
        Binding(
            get: { environment.userProfile.baseCurrency },
            set: { environment.applyBaseCurrency($0) }
        )
    }

    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { environment.userProfile.remindersEnabled },
            set: { environment.applyRemindersEnabled($0) }
        )
    }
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
    let existingCategories: [Category]
    let onSave: (CategoryDraft) -> Void
    @Environment(\.dismiss) private var dismiss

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
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }

                Section(copy.categoryColor) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 12) {
                        ForEach(colorHexes, id: \.self) { colorHex in
                            Button {
                                draft.colorHex = colorHex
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
                    }
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }
            .navigationTitle(draft.existingID == nil ? copy.addCategory : copy.editCategory)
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
        switch copy.language {
        case .russian:
            return "Категория с таким названием уже существует"
        case .english:
            return "A category with this name already exists"
        case .thai:
            return "มีหมวดหมู่ชื่อนี้อยู่แล้ว"
        }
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
