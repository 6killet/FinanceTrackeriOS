import SwiftUI
import UIKit

struct HistoryView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel: HistoryViewModel
    @State private var editingDraft: HistoryTransactionDraft?
    @State private var coachAnimationTrigger = 0
    @State private var coachTask: Task<Void, Never>?
    @State private var coachOverlayVisible = false
    @State private var coachOverlayTask: Task<Void, Never>?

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
                            .frame(height: 124)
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(2)

                if isHistoryCoachActive && coachOverlayVisible {
                    coachOverlay
                        .zIndex(3)
                }
            }
            .background(historyBackground)
            .allowsHitTesting(isHistoryCoachActive == false)
            .overlay {
                if isHistoryCoachActive {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                }
            }
            .onAppear {
                environment.startHistoryCoachIfNeeded()
                updateCoachTask()
                updateCoachOverlayVisibility()
            }
            .onChange(of: environment.historyCoachPhase) { _, _ in
                updateCoachTask()
                updateCoachOverlayVisibility()
            }
            .onDisappear {
                coachTask?.cancel()
                coachOverlayTask?.cancel()
                coachOverlayVisible = false
            }
            .sheet(item: $editingDraft) { draft in
                    NavigationStack {
                        HistoryTransactionEditor(
                            copy: environment.copy,
                            draft: draft,
                            categories: environment.container.transactionStore.categories,
                            onCancel: {
                                editingDraft = nil
                            },
                            onSave: { updatedDraft in
                                viewModel.updateTransaction(updatedDraft.makeTransaction())
                                editingDraft = nil
                            }
                        )
                    }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private var isHistoryCoachActive: Bool {
        switch environment.historyCoachPhase {
        case .historyIntro, .historyPicturePrompt:
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private var coachOverlay: some View {
        GeometryReader { proxy in
            IgguCoachOverlayCard(
                text: coachMessageText,
                animationTrigger: coachAnimationTrigger,
                copy: environment.copy,
                textSize: 19,
                millisecondsPerCharacter: 70
            )
            .padding(.horizontal, 18)
            .padding(.top, max(proxy.safeAreaInsets.top + 118, 140))
        }
        .animation(.spring(response: 0.46, dampingFraction: 0.86), value: environment.historyCoachPhase)
    }

    private var coachMessageText: String {
        switch environment.historyCoachPhase {
        case .historyIntro:
            return environment.copy.historyCoachIntroMessage
        case .historyPicturePrompt:
            return environment.copy.historyCoachPicturePromptMessage
        default:
            return ""
        }
    }

    private func updateCoachTask() {
        coachTask?.cancel()

        guard let phase = environment.historyCoachPhase else { return }
        guard phase == .historyIntro || phase == .historyPicturePrompt else { return }

        coachAnimationTrigger += 1
        let message = coachMessageText
        coachTask = Task { [phase] in
            let delay = coachDisplayDuration(for: message, millisecondsPerCharacter: 70)
            try? await Task.sleep(nanoseconds: delay * 1_000_000)
            guard Task.isCancelled == false else { return }

            await MainActor.run {
                switch phase {
                case .historyIntro:
                    environment.advanceHistoryCoachToPicturePrompt()
                case .historyPicturePrompt:
                    environment.advanceHistoryCoachToPicture()
                default:
                    break
                }
            }
        }
    }

    private func updateCoachOverlayVisibility() {
        coachOverlayTask?.cancel()

        guard isHistoryCoachActive else {
            withAnimation(.easeOut(duration: 0.18)) {
                coachOverlayVisible = false
            }
            return
        }

        guard coachOverlayVisible == false else { return }

        coachOverlayTask = Task {
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard Task.isCancelled == false else { return }

            await MainActor.run {
                withAnimation(.spring(response: 0.46, dampingFraction: 0.86)) {
                    coachOverlayVisible = true
                }
            }
        }
    }

    private func coachDisplayDuration(for text: String, millisecondsPerCharacter: UInt64) -> UInt64 {
        let typing = UInt64(text.count) * millisecondsPerCharacter
        return typing + 1_000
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
                        ? Color.white.opacity(0.12)
                        : Color.white.opacity(0.92)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.10)
                        : Color.white.opacity(0.72),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.08), radius: 14, y: 8)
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

    private var historySecondaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.56) : Color.primary.opacity(0.48)
    }

    private var historyTertiaryTextColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.42) : Color.primary.opacity(0.34)
    }

    private var historyButtonBackgroundColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.10) : Color.white.opacity(0.62)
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
    var note: String
    var createdAt: Date

    init(transaction: Transaction) {
        id = transaction.id
        originalTransaction = transaction
        type = transaction.type
        category = transaction.category
        amountText = Self.decimalText(fromMinorUnits: transaction.amountMinorUnits)
        note = transaction.note
        createdAt = transaction.createdAt
    }

    func makeTransaction() -> Transaction {
        Transaction(
            id: originalTransaction.id,
            type: type,
            amount: Decimal(Self.minorUnits(from: amountText)) / 100,
            currencyCode: originalTransaction.currencyCode,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: min(createdAt, Date())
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
    let onCancel: () -> Void
    let onSave: (HistoryTransactionDraft) -> Void

    @State private var editedDraft: HistoryTransactionDraft

    init(
        copy: AppCopy,
        draft: HistoryTransactionDraft,
        categories: [Category],
        onCancel: @escaping () -> Void,
        onSave: @escaping (HistoryTransactionDraft) -> Void
    ) {
        self.copy = copy
        self.draft = draft
        self.categories = categories
        self.onCancel = onCancel
        self.onSave = onSave
        _editedDraft = State(initialValue: draft)
    }

    var body: some View {
        Form {
            Picker(copy.transaction, selection: $editedDraft.type) {
                Text(copy.expense).tag(TransactionType.expense)
                Text(copy.income).tag(TransactionType.income)
            }
            .pickerStyle(.segmented)

            Picker(categoryTitle, selection: $editedDraft.category) {
                ForEach(categories) { category in
                    Label(copy.localizedCategoryName(category.name), systemImage: category.icon)
                        .tag(category)
                }
            }

            TextField(amountPlaceholder, text: $editedDraft.amountText)
                .keyboardType(.decimalPad)

            TextField(notePlaceholder, text: $editedDraft.note, axis: .vertical)
                .lineLimit(2...4)

            DatePicker(
                copy.changeTime,
                selection: $editedDraft.createdAt,
                in: ...Date(),
                displayedComponents: [.date, .hourAndMinute]
            )
        }
        .navigationTitle(editTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(copy.cancel) {
                    onCancel()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button(copy.save) {
                    editedDraft.createdAt = min(editedDraft.createdAt, Date())
                    onSave(editedDraft)
                }
                .disabled(HistoryTransactionDraft.minorUnits(from: editedDraft.amountText) <= 0)
            }
        }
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

    private var categoryTitle: String {
        copy.categoryTitle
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
