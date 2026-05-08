import SwiftUI
import UIKit

struct HistoryView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel: HistoryViewModel
    @State private var editingDraft: HistoryTransactionDraft?
    @State private var keyboardHeight: CGFloat = 0

    init(viewModel: HistoryViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        GeometryReader { proxy in
            let dateCardWidth = max(proxy.size.width - 32, 0)
            let entryCardWidth = dateCardWidth * 0.95
            let headerTopPadding = AnalyzeScreenLayout.topPadding(for: proxy.safeAreaInsets.top)
            let menuHeight: CGFloat = 30
            let headerInsetHeight = headerTopPadding + menuHeight + AnalyzeScreenLayout.menuBottomSpacing

            ZStack(alignment: .top) {
                historyBackground

                List {
                    ForEach(viewModel.sections) { section in
                        Section {
                            ForEach(section.transactions, id: \.id) { transaction in
                                HStack {
                                    Spacer(minLength: 0)

                                    transactionRow(transaction)
                                        .frame(width: entryCardWidth)

                                    Spacer(minLength: 0)
                                }
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                            }
                        } header: {
                            dayHeader(section)
                                .frame(width: dateCardWidth)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                                .padding(.bottom, 8)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .safeAreaInset(edge: .top) {
                    Color.clear
                        .frame(height: headerInsetHeight)
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 10) {
                        if let pendingUndoTransaction = viewModel.pendingUndoTransaction {
                            undoBanner(for: pendingUndoTransaction)
                        }

                        Color.clear
                            .frame(height: 156)
                    }
                }
                .zIndex(0)

                if viewModel.sections.isEmpty && viewModel.isLoading == false {
                    emptyState
                        .padding(.horizontal, 24)
                        .padding(.top, headerInsetHeight)
                        .padding(.bottom, 124)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .zIndex(1)
                }

                AnalyzeTopHeader(currentScreen: .history)
                    .padding(.horizontal, AnalyzeScreenLayout.horizontalPadding)
                    .padding(.top, headerTopPadding)
                    .padding(.bottom, AnalyzeScreenLayout.menuBottomSpacing)
                    .zIndex(2)

                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        historyMonthMenu

                        if environment.activeAccounts.isEmpty == false {
                            historyAccountMenu
                        }
                    }
                    .padding(.bottom, proxy.safeAreaInsets.bottom + 116)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(2)

                if let editingDraft {
                    Color.black.opacity(0.16)
                        .ignoresSafeArea()
                        .zIndex(3)

                    HistoryTransactionEditor(
                        copy: environment.copy,
                        draft: editingDraft,
                        categories: environment.container.transactionStore.categories,
                        currencies: environment.activeCurrencies,
                        accounts: environment.activeAccounts,
                        onCancel: {
                            self.editingDraft = nil
                        },
                        onSave: { updatedDraft in
                            viewModel.updateTransaction(updatedDraft.makeTransaction())
                            self.editingDraft = nil
                        }
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, editorBottomPadding(safeAreaBottom: proxy.safeAreaInsets.bottom))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(4)
                }
            }
            .background(historyBackground)
            .ignoresSafeArea(.keyboard)
            .animation(.spring(response: 0.24, dampingFraction: 0.9), value: editingDraft?.id)
            .animation(.spring(response: 0.22, dampingFraction: 0.92), value: keyboardHeight)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
                guard
                    let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
                else { return }

                keyboardHeight = frame.height
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardHeight = 0
            }
            .onAppear {
                syncHistoryAccountSelection()
            }
            .onChange(of: environment.accounts) { _, _ in
                syncHistoryAccountSelection()
            }
        }
    }

    private var historyMonthMenu: some View {
        Menu {
            Button(environment.copy.historyRecentDaysFilterTitle) {
                viewModel.showRecentDays()
            }

            if viewModel.monthOptions.isEmpty == false {
                Divider()
            }

            ForEach(viewModel.monthOptions) { option in
                Button(monthTitle(for: option.startDate)) {
                    viewModel.showMonth(startDate: option.startDate)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 13, weight: .black))

                Text(selectedHistoryPeriodTitle)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .lineLimit(1)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .black))
            }
            .foregroundStyle(historyFilterTextColor)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                Capsule(style: .continuous)
                    .fill(historyFilterBackgroundColor)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(
                        colorScheme == .dark
                            ? Color.white.opacity(0.10)
                            : Color.white.opacity(0.68),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(0.08), radius: 14, y: 8)
        }
    }

    private var selectedHistoryPeriodTitle: String {
        guard let selectedMonthStart = viewModel.selectedMonthStart else {
            return environment.copy.historyRecentDaysFilterTitle
        }

        return monthTitle(for: selectedMonthStart)
    }

    private var historyAccountMenu: some View {
        Menu {
            Button(environment.copy.allAccounts) {
                viewModel.selectAccount(id: nil)
            }

            Divider()

            ForEach(environment.activeAccounts) { account in
                Button(environment.copy.localizedAccountName(account)) {
                    viewModel.selectAccount(id: account.id)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 13, weight: .black))

                Text(selectedHistoryAccountTitle)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .lineLimit(1)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .black))
            }
            .foregroundStyle(historyFilterTextColor)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                Capsule(style: .continuous)
                    .fill(historyFilterBackgroundColor)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.68), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 14, y: 8)
        }
    }

    private var selectedHistoryAccountTitle: String {
        guard let selectedAccountID = viewModel.selectedAccountID else {
            return environment.copy.allAccounts
        }

        guard let account = environment.activeAccounts.first(where: { $0.id == selectedAccountID }) else {
            return environment.copy.allAccounts
        }

        return environment.copy.localizedAccountName(account)
    }

    private func syncHistoryAccountSelection() {
        guard environment.activeAccounts.isEmpty == false else {
            if viewModel.selectedAccountID != nil {
                viewModel.selectAccount(id: nil)
            }
            return
        }

        if let selectedAccountID = viewModel.selectedAccountID,
           environment.activeAccounts.contains(where: { $0.id == selectedAccountID }) {
            return
        }

        viewModel.selectAccount(id: nil)
    }

    private func monthTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: environment.copy.localeIdentifier)
        formatter.calendar = Calendar.current
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: date).capitalized(with: formatter.locale)
    }

    private func editorBottomPadding(safeAreaBottom: CGFloat) -> CGFloat {
        guard keyboardHeight > 0 else {
            return safeAreaBottom + 106
        }

        return keyboardHeight + 14
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Text(environment.copy.historyEmptyTitle)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.52))
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            Text(environment.copy.historyEmptySubtitle)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.38))
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 320)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
    }

    private func undoBanner(for transaction: Transaction) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(deleteActionTitle)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.88))

                Text(undoSubtitle(for: transaction))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.54))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button(undoActionTitle) {
                viewModel.undoLastDeletion()
            }
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Capsule(style: .continuous).fill(AppPalette.teal))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? Color.black
                        : Color.white.opacity(0.92)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.14)
                        : Color.white.opacity(0.72),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08), radius: 14, y: 8)
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var historyBackground: some View {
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
                .fill(AppPalette.backgroundBlueSpot.opacity(0.08))
                .frame(width: 280, height: 280)
                .blur(radius: 48)
                .offset(x: -120, y: -220)

            Circle()
                .fill(AppPalette.backgroundPurpleSpot.opacity(0.08))
                .frame(width: 300, height: 300)
                .blur(radius: 52)
                .offset(x: 140, y: 260)
        }
        .ignoresSafeArea()
    }

    private func dayHeader(_ section: HistoryDaySection) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(dayNumber(for: section.date))
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundStyle(historyPrimaryTextColor)
                .frame(minWidth: 54, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Text(weekdayText(for: section.date))
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(historySecondaryTextColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(monthYearText(for: section.date))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(historyPrimaryTextColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(netAmountText(for: section))
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(netAmountColor(for: section))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .frame(width: 118, alignment: .trailing)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.white.opacity(0.84))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.72), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 16, y: 8)
    }

    private func transactionRow(_ transaction: Transaction) -> some View {
        let style = style(for: transaction)

        return HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle()
                    .fill(style.badgeBackground)
                    .frame(width: 46, height: 46)

                Image(systemName: style.symbol)
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(.white)

                Text(timeText(for: transaction.occurredAt))
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(1)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.black.opacity(0.30))
                    )
                    .offset(x: 0, y: 19)

            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(standardizedCategoryTitle(for: transaction))
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(historyPrimaryTextColor)
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
                    .layoutPriority(1)

                if let subtitle = userInputSubtitle(for: transaction) {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(historyTertiaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            Spacer(minLength: 8)

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(signedAmountText(for: transaction))
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(style.amountColor)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)

                    if let convertedAmountText = convertedAmountText(for: transaction) {
                        Text(convertedAmountText)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.42))
                            .multilineTextAlignment(.trailing)
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                    }
                }
                .frame(width: 104, alignment: .trailing)

                Menu {
                    Button {
                        editingDraft = HistoryTransactionDraft(transaction: transaction)
                    } label: {
                        Label(editActionTitle, systemImage: "pencil")
                    }

                    Button(role: .destructive) {
                        viewModel.deleteTransaction(id: transaction.id)
                    } label: {
                        Label(deleteActionTitle, systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(historyPrimaryTextColor)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .fill(historyButtonBackgroundColor)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(style.rowBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.white.opacity(0.72), lineWidth: 1)
        )
        .overlay(alignment: .top) {
            if environment.activeAccounts.isEmpty == false,
               let account = account(for: transaction) {
                transactionAccountBadge(account)
                    .offset(y: -10)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button(role: .destructive) {
                viewModel.deleteTransaction(id: transaction.id)
            } label: {
                Label(deleteActionTitle, systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                editingDraft = HistoryTransactionDraft(transaction: transaction)
            } label: {
                Label(editActionTitle, systemImage: "pencil")
            }
            .tint(AppPalette.teal)
        }
    }

    private var historyPrimaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.84) : Color.primary.opacity(0.96)
    }

    private var historyFilterTextColor: Color {
        colorScheme == .dark ? Color.white : Color.primary.opacity(0.96)
    }

    private var historyFilterBackgroundColor: Color {
        colorScheme == .dark ? Color(red: 0.12, green: 0.13, blue: 0.16) : Color.white
    }

    private var historySecondaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.56) : Color.primary.opacity(0.48)
    }

    private var historyTertiaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.42) : Color.primary.opacity(0.34)
    }

    private var historyButtonBackgroundColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.10) : Color.white.opacity(0.62)
    }

    private func account(for transaction: Transaction) -> Account? {
        environment.accounts.first { $0.id == transaction.accountID }
    }

    private func transactionAccountBadge(_ account: Account) -> some View {
        Text(environment.copy.localizedAccountName(account))
            .font(.system(size: 10, weight: .black, design: .rounded))
            .foregroundStyle(AppPalette.teal)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.94))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(AppPalette.teal.opacity(0.24), lineWidth: 1)
            )
            .shadow(color: AppPalette.teal.opacity(0.12), radius: 8, y: 3)
    }

    private func dayNumber(for date: Date) -> String {
        Self.formattedDate(date, format: "dd", locale: locale(for: environment.appLanguage))
    }

    private func weekdayText(for date: Date) -> String {
        Self.formattedDate(date, format: "EEEE", locale: locale(for: environment.appLanguage)).capitalized
    }

    private func monthYearText(for date: Date) -> String {
        Self.formattedDate(date, format: "LLLL yyyy", locale: locale(for: environment.appLanguage)).capitalized
    }

    private func timeText(for date: Date) -> String {
        Self.formattedDate(date, format: "HH:mm", locale: locale(for: environment.appLanguage))
    }

    private func netAmountText(for section: HistoryDaySection) -> String {
        let net = dayNetMinorUnits(for: section)
        let absolute = CurrencyFormatter.string(for: abs(net), currencyCode: environment.userProfile.baseCurrency)
        return "\(net >= 0 ? "+" : "-")\(absolute)"
    }

    private func netAmountColor(for section: HistoryDaySection) -> Color {
        let net = dayNetMinorUnits(for: section)
        return net >= 0 ? AppPalette.teal : AppPalette.red
    }

    private func signedAmountText(for transaction: Transaction) -> String {
        let absolute = CurrencyFormatter.string(
            for: transaction.amountMinorUnits,
            currencyCode: transaction.currencyCode
        )
        return "\(transaction.type == .income ? "+" : "-")\(absolute)"
    }

    private func convertedAmountText(for transaction: Transaction) -> String? {
        let displayCurrencyCode = environment.userProfile.baseCurrency
        guard transaction.currencyCode != displayCurrencyCode else { return nil }

        let convertedMinorUnits = environment.convertedMinorUnits(
            transaction.amountMinorUnits,
            from: transaction.currencyCode,
            to: displayCurrencyCode
        )
        let absolute = CurrencyFormatter.string(
            for: convertedMinorUnits,
            currencyCode: displayCurrencyCode
        )

        return "\(transaction.type == .income ? "+" : "-")\(absolute)"
    }

    private func dayNetMinorUnits(for section: HistoryDaySection) -> Int {
        let displayCurrencyCode = environment.userProfile.baseCurrency

        return section.transactions.reduce(0) { partialResult, transaction in
            let convertedMinorUnits = environment.convertedMinorUnits(
                transaction.amountMinorUnits,
                from: transaction.currencyCode,
                to: displayCurrencyCode
            )

            return partialResult + (transaction.type == .income ? convertedMinorUnits : -convertedMinorUnits)
        }
    }

    private func standardizedCategoryTitle(for transaction: Transaction) -> String {
        let trimmedCategoryName = transaction.category.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedCategoryName.isEmpty == false else {
            return environment.copy.fallbackTransactionTitle(for: transaction.type)
        }

        return environment.copy.localizedCategoryName(trimmedCategoryName)
    }

    private func userInputSubtitle(for transaction: Transaction) -> String? {
        let trimmedNote = transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedNote.isEmpty == false else { return nil }
        return trimmedNote
    }

    private func style(for transaction: Transaction) -> HistoryTransactionStyle {
        let text = "\(transaction.category.name) \(transaction.note) \(transaction.rawInput)".lowercased()
        let symbol = resolvedSymbol(
            preferred: transaction.category.icon,
            fallback: transaction.type == .income
                ? fallbackIncomeSymbol(for: text)
                : fallbackExpenseSymbol(for: text)
        )
        let categoryColor = Color(hex: transaction.category.colorHex)
        let badgeBackground = LinearGradient(
            colors: [
                categoryColor.opacity(0.96),
                categoryColor.opacity(0.72)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return HistoryTransactionStyle(
            symbol: symbol,
            badgeBackground: badgeBackground,
            rowBackground: AnyShapeStyle(categoryColor.opacity(transaction.type == .income ? 0.16 : 0.14)),
            amountColor: transaction.type == .income ? AppPalette.teal : AppPalette.red
        )
    }

    private func resolvedSymbol(preferred: String, fallback: String) -> String {
        Self.isValidSymbol(preferred) ? preferred : fallback
    }

    private func fallbackExpenseSymbol(for text: String) -> String {
        if text.contains("food") || text.contains("coffee") || text.contains("drink") || text.contains("cafe")
            || text.contains("еда") || text.contains("кофе") || text.contains("кафе") {
            return "fork.knife"
        }

        if text.contains("transport") || text.contains("taxi") || text.contains("fuel") || text.contains("gas")
            || text.contains("бензин") || text.contains("проезд") || text.contains("транспорт") || text.contains("такси") {
            return "car.fill"
        }

        if text.contains("home") || text.contains("rent") || text.contains("repair")
            || text.contains("дом") || text.contains("аренда") {
            return "house.fill"
        }

        if text.contains("shop") || text.contains("market") || text.contains("store")
            || text.contains("магазин") || text.contains("покуп") {
            return "bag.fill"
        }

        return "tag.fill"
    }

    private func fallbackIncomeSymbol(for text: String) -> String {
        if text.contains("salary") || text.contains("pay") || text.contains("bonus")
            || text.contains("зарплата") || text.contains("доход") || text.contains("премия") {
            return "banknote.fill"
        }

        return "arrow.down.circle.fill"
    }

    private func locale(for language: AppLanguage) -> Locale {
        Locale(identifier: language.copy.localeIdentifier)
    }

    private var editActionTitle: String {
        environment.copy.editAction
    }

    private var deleteActionTitle: String {
        environment.copy.deleteAction
    }

    private var undoActionTitle: String {
        environment.copy.undoAction
    }

    private func undoSubtitle(for transaction: Transaction) -> String {
        let title = userInputSubtitle(for: transaction) ?? standardizedCategoryTitle(for: transaction)

        return environment.copy.undoDeletionSubtitle(title)
    }

    private static func formattedDate(_ date: Date, format: String, locale: Locale) -> String {
        let formatter = dateFormatter(format: format, locale: locale)
        return formatter.string(from: date)
    }

    private static func dateFormatter(format: String, locale: Locale) -> DateFormatter {
        let key = "\(locale.identifier)|\(format)"

        if let formatter = dateFormatterCache[key] {
            return formatter
        }

        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = format
        dateFormatterCache[key] = formatter
        return formatter
    }

    private static func isValidSymbol(_ symbol: String) -> Bool {
        if let cached = symbolValidationCache[symbol] {
            return cached
        }

        let isValid = UIImage(systemName: symbol) != nil
        symbolValidationCache[symbol] = isValid
        return isValid
    }

    private static var dateFormatterCache: [String: DateFormatter] = [:]
    private static var symbolValidationCache: [String: Bool] = [:]
}

private struct HistoryTransactionStyle {
    let symbol: String
    let badgeBackground: LinearGradient
    let rowBackground: AnyShapeStyle
    let amountColor: Color
}

private struct HistoryTransactionDraft: Identifiable {
    let id: UUID
    let originalTransaction: Transaction
    var type: TransactionType
    var category: Category
    var amountText: String
    var currencyCode: String
    var accountID: String
    var note: String
    var createdAt: Date

    init(transaction: Transaction) {
        id = transaction.id
        originalTransaction = transaction
        type = transaction.type
        category = transaction.category
        amountText = Self.decimalText(fromMinorUnits: transaction.amountMinorUnits)
        currencyCode = transaction.currencyCode
        accountID = transaction.accountID
        note = transaction.note
        createdAt = transaction.createdAt
    }

    func makeTransaction() -> Transaction {
        Transaction(
            id: originalTransaction.id,
            type: type,
            amount: Decimal(Self.minorUnits(from: amountText)) / 100,
            currencyCode: currencyCode,
            accountID: accountID,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: min(createdAt, Date()),
            clientIdempotencyKey: originalTransaction.clientIdempotencyKey,
            syncStatus: originalTransaction.syncStatus,
            retryCount: originalTransaction.retryCount,
            nextRetryAt: originalTransaction.nextRetryAt,
            deletedAt: originalTransaction.deletedAt
        )
    }

    private static func decimalText(fromMinorUnits minorUnits: Int) -> String {
        let amount = Decimal(minorUnits) / 100
        return NSDecimalNumber(decimal: amount).stringValue
    }

    static func minorUnits(from text: String) -> Int {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")

        guard let value = Decimal(string: normalized), value > 0 else {
            return 0
        }

        let result = (value * Decimal(100)).roundedDecimal()
        return NSDecimalNumber(decimal: result).intValue
    }
}

private struct HistoryTransactionEditor: View {
    let copy: AppCopy
    let draft: HistoryTransactionDraft
    let categories: [Category]
    let currencies: [String]
    let accounts: [Account]
    let onCancel: () -> Void
    let onSave: (HistoryTransactionDraft) -> Void

    @State private var editedDraft: HistoryTransactionDraft
    @FocusState private var isAmountFocused: Bool
    @FocusState private var isNoteFocused: Bool

    init(
        copy: AppCopy,
        draft: HistoryTransactionDraft,
        categories: [Category],
        currencies: [String],
        accounts: [Account],
        onCancel: @escaping () -> Void,
        onSave: @escaping (HistoryTransactionDraft) -> Void
    ) {
        self.copy = copy
        self.draft = draft
        self.categories = categories
        self.currencies = ([draft.currencyCode] + currencies).reduce(into: [String]()) { result, currencyCode in
            guard result.contains(currencyCode) == false else { return }
            result.append(currencyCode)
        }
        self.accounts = accounts
        self.onCancel = onCancel
        self.onSave = onSave
        _editedDraft = State(initialValue: draft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(editTitle)
                    .font(.headline.weight(.black))
                    .foregroundStyle(primaryTextColor)

                Spacer(minLength: 0)

                Button {
                    onCancel()
                } label: {
                    Text(copy.cancel)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(secondaryTextColor)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                transactionTypeButton(title: copy.income, type: .income, tint: AppPalette.green)
                transactionTypeButton(title: copy.expense, type: .expense, tint: AppPalette.red)
            }

            categoryMenu

            if accounts.isEmpty == false {
                accountMenu
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(amountPlaceholder)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(secondaryTextColor)

                    TextField(amountPlaceholder, text: $editedDraft.amountText)
                        .keyboardType(.decimalPad)
                        .font(.headline.weight(.black))
                        .foregroundStyle(primaryTextColor)
                        .focused($isAmountFocused)
                }
                .padding(.horizontal, 12)
                .frame(height: 52)
                .background(fieldBackground)

                currencyMenu
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(notePlaceholder)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(secondaryTextColor)

                TextField(notePlaceholder, text: limitedNote, axis: .vertical)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(primaryTextColor)
                    .focused($isNoteFocused)
                    .lineLimit(2...3)
            }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(fieldBackground)

            DatePicker(
                copy.changeTime,
                selection: $editedDraft.createdAt,
                in: ...Date(),
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .foregroundStyle(primaryTextColor)
            .environment(\.colorScheme, .light)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                editedDraft.createdAt = min(editedDraft.createdAt, Date())
                onSave(editedDraft)
            } label: {
                Text(copy.save)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(editedDraft.type == .income ? AppPalette.green : AppPalette.teal)
                    )
            }
            .buttonStyle(.plain)
            .disabled(isSaveDisabled)
            .opacity(isSaveDisabled ? 0.55 : 1)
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

    private var editTitle: String {
        copy.editTransactionTitle
    }

    private var amountPlaceholder: String {
        copy.amountPlaceholder
    }

    private var notePlaceholder: String {
        copy.notePlaceholder
    }

    private var limitedNote: Binding<String> {
        Binding(
            get: { editedDraft.note },
            set: { newValue in
                editedDraft.note = String(newValue.prefix(Transaction.maxNoteLength))
            }
        )
    }

    private var categoryTitle: String {
        copy.categoryTitle
    }

    private var currencyTitle: String {
        copy.currency
    }

    private var accountTitle: String {
        copy.account
    }

    private var primaryTextColor: Color {
        Color.black.opacity(0.84)
    }

    private var secondaryTextColor: Color {
        Color.black.opacity(0.56)
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color.black.opacity(0.05))
    }

    private var isSaveDisabled: Bool {
        HistoryTransactionDraft.minorUnits(from: editedDraft.amountText) <= 0
    }

    private func transactionTypeButton(
        title: String,
        type: TransactionType,
        tint: Color
    ) -> some View {
        let isSelected = editedDraft.type == type

        return Button {
            editedDraft.type = type
        } label: {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: 0)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body.weight(.bold))
            }
            .foregroundStyle(isSelected ? .white : tint)
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? tint : tint.opacity(0.10))
            )
        }
        .buttonStyle(.plain)
    }

    private var categoryMenu: some View {
        Menu {
            ForEach(categories) { category in
                Button {
                    editedDraft.category = category
                } label: {
                    Label(copy.localizedCategoryName(category.name), systemImage: category.icon)
                }
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color(hex: editedDraft.category.colorHex).opacity(0.16))

                    Image(systemName: editedDraft.category.icon)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color(hex: editedDraft.category.colorHex))
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(categoryTitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(secondaryTextColor)

                    Text(copy.localizedCategoryName(editedDraft.category.name))
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(primaryTextColor)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.down")
                    .font(.caption.weight(.black))
                    .foregroundStyle(secondaryTextColor)
            }
            .padding(.horizontal, 12)
            .frame(height: 52)
            .background(fieldBackground)
        }
        .buttonStyle(.plain)
    }

    private var accountMenu: some View {
        Menu {
            ForEach(accounts) { account in
                Button(copy.localizedAccountName(account)) {
                    editedDraft.accountID = account.id
                }
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(AppPalette.teal.opacity(0.14))

                    Image(systemName: "creditcard.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AppPalette.teal)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(accountTitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(secondaryTextColor)

                    Text(selectedAccountName)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(primaryTextColor)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.down")
                    .font(.caption.weight(.black))
                    .foregroundStyle(secondaryTextColor)
            }
            .padding(.horizontal, 12)
            .frame(height: 52)
            .background(fieldBackground)
        }
        .buttonStyle(.plain)
    }

    private var selectedAccountName: String {
        if let account = accounts.first(where: { $0.id == editedDraft.accountID })
            ?? accounts.first {
            return copy.localizedAccountName(account)
        }

        return copy.localizedAccountName(Account.systemAccounts[0])
    }

    private var currencyMenu: some View {
        Menu {
            ForEach(currencies, id: \.self) { currencyCode in
                Button(currencyCode) {
                    editedDraft.currencyCode = currencyCode
                }
            }
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(currencyTitle)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(secondaryTextColor)

                    Text(editedDraft.currencyCode)
                        .font(.headline.weight(.black))
                        .foregroundStyle(primaryTextColor)
                }

                Image(systemName: "chevron.down")
                    .font(.caption.weight(.black))
                    .foregroundStyle(primaryTextColor)
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(fieldBackground)
        }
        .buttonStyle(.plain)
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

struct HistoryView_Previews: PreviewProvider {
    static var previews: some View {
        HistoryView(viewModel: HistoryViewModel(container: .makePreview()))
            .environmentObject(AppEnvironment.bootstrap())
    }
}
