import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case russian = "ru"
    case english = "en"
    case thai = "th"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case portuguese = "pt"
    case japanese = "ja"
    case korean = "ko"
    case chineseSimplified = "zh-Hans"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .russian:
            return "Русский"
        case .english:
            return "English"
        case .thai:
            return "ไทย"
        case .spanish:
            return "Español"
        case .french:
            return "Français"
        case .german:
            return "Deutsch"
        case .portuguese:
            return "Português"
        case .japanese:
            return "日本語"
        case .korean:
            return "한국어"
        case .chineseSimplified:
            return "简体中文"
        }
    }

    var nativeSubtitle: String {
        switch self {
        case .russian:
            return "Русский интерфейс"
        case .english:
            return "English interface"
        case .thai:
            return "อินเทอร์เฟซภาษาไทย"
        case .spanish:
            return "Interfaz en español"
        case .french:
            return "Interface en français"
        case .german:
            return "Deutsche Benutzeroberfläche"
        case .portuguese:
            return "Interface em português"
        case .japanese:
            return "日本語インターフェース"
        case .korean:
            return "한국어 인터페이스"
        case .chineseSimplified:
            return "简体中文界面"
        }
    }

    var searchTokens: [String] {
        switch self {
        case .russian: return ["russian", "russkiy", "русский", "ru"]
        case .english: return ["english", "английский", "en"]
        case .thai: return ["thai", "тайский", "ไทย", "th"]
        case .spanish: return ["spanish", "espanol", "español", "испанский", "es"]
        case .french: return ["french", "francais", "français", "французский", "fr"]
        case .german: return ["german", "deutsch", "немецкий", "de"]
        case .portuguese: return ["portuguese", "portugues", "português", "португальский", "pt"]
        case .japanese: return ["japanese", "nihongo", "японский", "日本語", "ja"]
        case .korean: return ["korean", "hangul", "корейский", "한국어", "ko"]
        case .chineseSimplified: return ["chinese", "mandarin", "simplified chinese", "китайский", "简体中文", "zh"]
        }
    }

    var localeIdentifier: String {
        switch self {
        case .russian: return "ru_RU"
        case .english: return "en_US"
        case .thai: return "th_TH"
        case .spanish: return "es_ES"
        case .french: return "fr_FR"
        case .german: return "de_DE"
        case .portuguese: return "pt_PT"
        case .japanese: return "ja_JP"
        case .korean: return "ko_KR"
        case .chineseSimplified: return "zh_Hans_CN"
        }
    }

    var copyLanguage: AppInterfaceLanguage {
        switch self {
        case .russian:
            return .russian
        case .thai:
            return .thai
        case .english, .spanish, .french, .german, .portuguese, .japanese, .korean, .chineseSimplified:
            return .english
        }
    }

    static func make(rawValue: String) -> AppLanguage {
        AppLanguage(rawValue: rawValue) ?? .english
    }

    var copy: AppCopy {
        AppCopy(language: self)
    }
}

enum HomeStreakStyle: String, CaseIterable, Identifiable {
    case original
    case compact
    case focus

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch (self, language.copyLanguage) {
        case (.original, .russian): return "Оригинальный"
        case (.original, .english): return "Original"
        case (.original, .thai): return "ต้นฉบับ"
        case (.compact, .russian): return "Компактный"
        case (.compact, .english): return "Compact"
        case (.compact, .thai): return "กะทัดรัด"
        case (.focus, .russian): return "Фокус"
        case (.focus, .english): return "Focus"
        case (.focus, .thai): return "โฟกัส"
        }
    }

    static func make(rawValue: String) -> HomeStreakStyle {
        HomeStreakStyle(rawValue: rawValue) ?? .original
    }
}

enum AppNotificationKind: String {
    case dailySave = "daily_save"
    case latePressure = "late_pressure"
    case recoveryDaily = "recovery_daily"
    case recoveryLate = "recovery_late"
    case inactiveDaily = "inactive_daily"
    case inactiveLate = "inactive_late"
    case winProgress = "win_progress"
}

enum AppNotificationUserState: String, CaseIterable, Identifiable {
    case active
    case recovery
    case inactive

    var id: String { rawValue }
}

enum AppNotificationWinEvent {
    case streak(Int)
    case threeEntriesToday
    case threeActiveDaysInSeven
}

enum AppInterfaceLanguage {
    case russian
    case english
    case thai
}

struct AppCopy {
    let appLanguage: AppLanguage
    private let language: AppInterfaceLanguage

    init(language: AppLanguage) {
        self.appLanguage = language
        self.language = language.copyLanguage
    }

    private enum IgguCopyState {
        case none
        case first
        case few
        case many
    }

    private func localized(_ key: String, fallback: String) -> String {
        AppLocalizer.localized(key, language: appLanguage, fallback: fallback)
    }

    private func formatted(_ key: String, fallback: String, _ arguments: CVarArg...) -> String {
        let template = AppLocalizer.localized(key, language: appLanguage, fallback: fallback)
        guard arguments.isEmpty == false else { return template }
        return String(format: template, locale: Locale(identifier: appLanguage.localeIdentifier), arguments: arguments)
    }

    private func stateText(_ key: String, fallback: String) -> String {
        localized(key, fallback: fallback)
    }

    private func localizedOptions(_ prefix: String, count: Int, fallback: [String]) -> [String] {
        let values = (1...count).map { localized("\(prefix).\($0)", fallback: "") }.filter { $0.isEmpty == false }
        return values.isEmpty ? fallback : values
    }

    private var igguStateKeyPrefix: String {
        "iggu.state"
    }

    private func igguStateKey(_ state: IgguCopyState) -> String {
        switch state {
        case .none: return "none"
        case .first: return "first"
        case .few: return "few"
        case .many: return "many"
        }
    }

    var daysInRow: String {
        localized("common.days_in_row", fallback: "days in a row")
    }

    var persistenceFailureTitle: String {
        localized("system.persistence_failure_title", fallback: "Unable to open your data")
    }

    var persistenceFailureMessage: String {
        localized("system.persistence_failure_message", fallback: "The app stopped in a safe mode so your entries are not silently lost. Relaunch the app and check that your device has free storage.")
    }

    var duplicateCategoryNameMessage: String {
        localized("settings.duplicate_category_name", fallback: "A category with this name already exists")
    }

    var notificationsDisabledTitle: String {
        localized("settings.notifications_disabled_title", fallback: "Notifications are disabled in iPhone Settings")
    }

    var notificationsDisabledMessage: String {
        localized("settings.notifications_disabled_message", fallback: "To receive reminders, open Settings > Notifications and allow them for the app.")
    }

    var openSystemSettings: String {
        localized("settings.open_system_settings", fallback: "Open Settings")
    }

    var feedbackTitle: String {
        localized("settings.feedback_title", fallback: "Feedback")
    }

    var feedbackInstructionTitle: String {
        localized("settings.feedback_instruction_title", fallback: "Send feedback through TestFlight")
    }

    var feedbackInstructionBody: String {
        localized("settings.feedback_instruction_body", fallback: "Open TestFlight, select Finance Tracker, and tap Send Beta Feedback. A screenshot plus a short note works best.")
    }

    var streakCardTitle: String {
        localized("home.streak_card_title", fallback: "Days in a row")
    }

    func igguDailyMessage(dayNumber: Int, totalTransactions: Int, todayEntriesCount: Int, isRecoveringAfterSkippedDay: Bool) -> String {
        let state = igguState(todayEntriesCount: todayEntriesCount)

        if dayNumber == 11, todayEntriesCount > 0 {
            return quickGestureTutorialIgguMessage
        }

        if isRecoveringAfterSkippedDay {
            switch state {
            case .none, .first:
                return recoveryIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
            case .few, .many:
                break
            }
        }

        if dayNumber <= 1 {
            if totalTransactions == 0 {
                return localized("iggu.day1.welcome", fallback: "Hi! I am Igu the iguana! We will get your money under control, because it roams around far too freely.")
            }

            return localized("iggu.day1.after_first_entry", fallback: "Nice. Now you know at least one expense. Tomorrow we add one more.")
        }

        if (3...4).contains(todayEntriesCount) {
            return randomizedIgguThirdFourthEntryMessage(dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
        }

        switch dayNumber {
        case 2...10:
            return localized("iggu.day\(dayNumber).\(igguStateKey(state))", fallback: randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount))
        default:
            return randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
        }
    }

    var quickGestureTutorialIgguMessage: String {
        localized("iggu.quick_gesture_tutorial", fallback: "Did you know there is a quick gesture for logging? Try pressing and pulling the ADD button upward")
    }

    var quickGestureDiscoveryHint: String {
        localized("iggu.quick_gesture_discovery", fallback: "Nice! Makes you wonder if other buttons have quick gestures too.")
    }

    private func igguState(todayEntriesCount: Int) -> IgguCopyState {
        switch todayEntriesCount {
        case 0: return .none
        case 1: return .first
        case 2...4: return .few
        default: return .many
        }
    }

    private func randomizedIgguMessage(state: IgguCopyState, dayNumber: Int, todayEntriesCount: Int) -> String {
        let phrases = localizedOptions(
            "iggu.random.\(igguStateKey(state))",
            count: 5,
            fallback: [
                "You are too close to a habit to give up now!",
                "Skip today and it all resets!",
                "We have gone too far already. Log the spending!",
                "Have a good day. But only if you add an entry.",
                "Today is definitely not the day to skip logging!"
            ]
        )

        let offset: Int
        switch state {
        case .none: offset = 11
        case .first: offset = 23
        case .few: offset = 37
        case .many: offset = 53
        }

        let index = abs(dayNumber * offset + todayEntriesCount) % phrases.count
        return phrases[index]
    }

    private func recoveryIgguMessage(state: IgguCopyState, dayNumber: Int, todayEntriesCount: Int) -> String {
        switch dayNumber {
        case 2...5:
            return localized(
                "iggu.recovery.day\(dayNumber).\(igguStateKey(state))",
                fallback: randomizedRecoveryIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
            )
        default:
            return randomizedRecoveryIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
        }
    }

    private func randomizedRecoveryIgguMessage(state: IgguCopyState, dayNumber: Int, todayEntriesCount: Int) -> String {
        let phrases = localizedOptions(
            "iggu.recovery.random.\(igguStateKey(state))",
            count: 15,
            fallback: [randomizedIgguMessage(state: state, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)]
        )

        let offset: Int
        switch state {
        case .none:
            offset = 67
        case .first:
            offset = 79
        case .few, .many:
            offset = 83
        }
        let index = abs(dayNumber * offset + todayEntriesCount) % phrases.count
        return phrases[index]
    }

    private func randomizedIgguThirdFourthEntryMessage(dayNumber: Int, todayEntriesCount: Int) -> String {
        let phrases = localizedOptions(
            "iggu.random.third_fourth_entry",
            count: 100,
            fallback: []
        )

        guard phrases.isEmpty == false else {
            return randomizedIgguMessage(state: .few, dayNumber: dayNumber, todayEntriesCount: todayEntriesCount)
        }

        let index = abs(dayNumber * 89 + todayEntriesCount * 31) % phrases.count
        return phrases[index]
    }

    func randomStreakCardMessage(streakCount: Int, hasTodayEntry: Bool) -> String {
        let phrases = streakCardMessages(streakCount: streakCount, hasTodayEntry: hasTodayEntry)
        return phrases.randomElement() ?? daysInRow
    }

    private func streakCardMessages(streakCount: Int, hasTodayEntry: Bool) -> [String] {
        if streakCount == 0 {
            return localizedOptions("streak_card.zero", count: 1, fallback: ["One entry and we begin!"])
        }

        guard hasTodayEntry else {
            return localizedOptions(
                "streak_card.missing",
                count: 6,
                fallback: [
                    "There is still no entry today!",
                    "Do not drop the counter!",
                    "It is your choice to log today or not",
                    "One entry and money is under control",
                    "Days in a row do not update themselves",
                    "Think about your spending!"
                ]
            )
        }

        switch streakCount {
        case 1:
            return localizedOptions("streak_card.1", count: 1, fallback: ["It is only the beginning!"])
        case 2:
            return localizedOptions("streak_card.2", count: 1, fallback: ["Make an entry tomorrow!"])
        case 3:
            return localizedOptions("streak_card.3", count: 1, fallback: ["Now that is a streak!"])
        case 4:
            return localizedOptions("streak_card.4", count: 1, fallback: ["You are doing well!"])
        case 5:
            return localizedOptions("streak_card.5", count: 1, fallback: ["Keeping the pace!"])
        case 6:
            return localizedOptions("streak_card.6", count: 1, fallback: ["Keep going!"])
        case 7:
            return localizedOptions("streak_card.7", count: 1, fallback: ["Already a week!"])
        case 8...11:
            return localizedOptions("streak_card.8_11", count: 3, fallback: ["You are in the game!", "Keep the streak going!", "Great streak!"])
        case 12...13:
            return localizedOptions("streak_card.12_13", count: 4, fallback: ["You are in the game!", "Keep the streak going!", "Great streak!", "Do not drop it now!"])
        case 14...29:
            return localizedOptions("streak_card.14_29", count: 4, fallback: ["Now it is a system!", "You are in control!", "That is a level!", "This is getting serious!"])
        default:
            return localizedOptions("streak_card.30_plus", count: 5, fallback: ["You are a machine!", "Nothing scares you now", "You cannot be stopped", "Control is the norm", "Machine!"])
        }
    }

    var quickInputPrompt: String {
        localized("home.quick_input_prompt", fallback: "Push here to add expense")
    }

    func randomQuickAddCTA(totalEntries: Int, hasTodayEntry: Bool) -> String {
        let phrases = quickAddCTAPhrases(totalEntries: totalEntries, hasTodayEntry: hasTodayEntry)
        return phrases.randomElement() ?? quickInputPrompt
    }

    private func quickAddCTAPhrases(totalEntries: Int, hasTodayEntry: Bool) -> [String] {
        if totalEntries <= 5 {
            return localizedOptions(
                "home.quick_add.early",
                count: 3,
                fallback: ["Tap and log the expense", "Come on, tap and log it", "Tap and log what you bought"]
            )
        }

        if totalEntries <= 20 {
            var phrases = localizedOptions(
                "home.quick_add.mid",
                count: 2,
                fallback: ["Log one more", "Logged it, money stays under control"]
            )

            if hasTodayEntry == false {
                phrases.append(localized("home.quick_add.need_one_today", fallback: "You need at least one today"))
            }

            return phrases
        }

        var phrases = localizedOptions(
            "home.quick_add.late",
            count: 2,
            fallback: ["Still in control?", "Do not lose the streak 🔥"]
        )

        if hasTodayEntry == false {
            phrases.append(localized("home.quick_add.need_one_today", fallback: "You need at least one today"))
        }

        return phrases
    }

    var tapToText: String {
        localized("home.tap_to_text", fallback: "TAP TO ADD YOUR EXPENSE")
    }

    var firstEntryCTA: String {
        localized("home.first_entry_cta", fallback: "ADD YOUR FIRST ENTRY")
    }

    var continueTodayCTA: String {
        localized("home.continue_today_cta", fallback: "KEEP GOING TODAY")
    }

    var firstEntryHint: String {
        localized("home.first_entry_hint", fallback: "Start with your first transaction today")
    }

    var initialOnboardingMessage: String {
        localized("onboarding.initial_message", fallback: "Just log your expenses.\nStart with one")
    }

    var initialOnboardingOkay: String {
        localized("common.ok", fallback: "OK")
    }

    var onboardingWelcomeTitle: String {
        localized("onboarding.welcome.title", fallback: "Hi! I'm Iggu.")
    }

    var onboardingWelcomeBody: String {
        localized("onboarding.welcome.body", fallback: "I'll keep an eye on your money.\nWell, help keep an eye on it — you're in charge.\nShall we start?")
    }

    var onboardingWelcomeHello: String {
        localized("onboarding.welcome.hello", fallback: "Hi!")
    }

    var onboardingWelcomeIggu: String {
        localized("onboarding.welcome.iggu", fallback: "I'm Iggu!")
    }

    var onboardingWelcomeMoneyLine: String {
        localized("onboarding.welcome.money_line", fallback: "I'll keep an eye on your money.")
    }

    var onboardingWelcomeWell: String {
        localized("onboarding.welcome.well", fallback: "Well,")
    }

    var onboardingWelcomeHelpWatch: String {
        localized("onboarding.welcome.help_watch", fallback: "help keep an eye on it")
    }

    var onboardingWelcomeUserInCharge: String {
        localized("onboarding.welcome.user_in_charge", fallback: "you're in charge.")
    }

    var onboardingWelcomeQuestion: String {
        localized("onboarding.welcome.question", fallback: "Shall we start?")
    }

    var onboardingWelcomeButton: String {
        localized("onboarding.welcome.button", fallback: "Start")
    }

    var onboardingManifestSlide1: String {
        localized("onboarding.manifest.slide1", fallback: "Modern apps became incredibly good at making you spend money.")
    }

    var onboardingManifestSlide2Line1: String {
        localized("onboarding.manifest.slide2.line1", fallback: "Food delivery.")
    }

    var onboardingManifestSlide2Line2: String {
        localized("onboarding.manifest.slide2.line2", fallback: "One-tap purchases.")
    }

    var onboardingManifestSlide2Line3: String {
        localized("onboarding.manifest.slide2.line3", fallback: "Endless subscriptions.")
    }

    var onboardingManifestSlide2Line4: String {
        localized("onboarding.manifest.slide2.line4", fallback: "Dopamine feeds.")
    }

    var onboardingManifestSlide3: String {
        localized("onboarding.manifest.slide3", fallback: "Most people don't have a spending problem. They have an awareness problem.")
    }

    var onboardingManifestSlide4: String {
        localized("onboarding.manifest.slide4", fallback: "Iggu helps you notice your money again. In ~5 seconds a day.")
    }

    var onboardingManifestButton: String {
        localized("onboarding.manifest.button", fallback: "Let's go")
    }

    var onboardingCurrencyTitle: String {
        localized("onboarding.currency.title", fallback: "Which currency should we use?")
    }

    var onboardingCurrencyBody: String {
        localized("onboarding.currency.body", fallback: "You can change it later in settings.")
    }

    var onboardingCurrencyButton: String {
        localized("onboarding.currency.button", fallback: "Done")
    }

    var onboardingCurrencySearchPlaceholder: String {
        localized("onboarding.currency.search", fallback: "Search currency")
    }

    var onboardingNotificationsTitle: String {
        localized("onboarding.notifications.title", fallback: "Allow reminders")
    }

    var onboardingNotificationsBody: String {
        localized("onboarding.notifications.body", fallback: "Without them you'll definitely forget to log it.\nI checked.")
    }

    var onboardingNotificationsForgetLine: String {
        localized("onboarding.notifications.forget_line", fallback: "Without them you'll definitely forget to log it.")
    }

    var onboardingNotificationsCheckedLine: String {
        localized("onboarding.notifications.checked_line", fallback: "I checked.")
    }

    var onboardingNotificationsButton: String {
        localized("onboarding.notifications.button", fallback: "Enable notifications")
    }

    var onboardingNotificationsSkip: String {
        localized("onboarding.notifications.skip", fallback: "Skip")
    }

    var onboardingInterfaceLine1: String {
        localized("onboarding.interface.line1", fallback: "This is the main screen.")
    }

    var onboardingInterfaceLine2: String {
        localized("onboarding.interface.line2", fallback: "All your money lives here.")
    }

    var onboardingInterfaceLine3: String {
        localized("onboarding.interface.line3", fallback: "Tap \"Expense\" or \"Income\" below —")
    }

    var onboardingInterfaceLine4: String {
        localized("onboarding.interface.line4", fallback: "or directly on the text in the middle.")
    }

    var onboardingInterfaceLine5: String {
        localized("onboarding.interface.line5", fallback: "Try it right now. 👇")
    }

    var onboardingInterfaceSkip: String {
        localized("onboarding.interface.skip", fallback: "Skip")
    }

    var onboardingParserHint: String {
        localized("onboarding.parser.hint", fallback: "Just write what you bought — I'll figure it out.")
    }

    var initialHomeCTA: String {
        localized("onboarding.initial_home_cta", fallback: "Tap here to add your first expense")
    }

    var initialComposerHint: String {
        localized("onboarding.initial_composer_hint", fallback: "Just enter how much you spent and what on")
    }

    var onboardingComposerStage1: String {
        localized("onboarding.composer.stage1", fallback: "Just write what you bought and for how much — I'll figure it out myself.")
    }

    var onboardingComposerStage2: String {
        localized("onboarding.composer.stage2", fallback: "You can simply write an amount, and I'll record the expense in \"Other\".")
    }

    var onboardingComposerStage3: String {
        localized("onboarding.composer.stage3", fallback: "Or write the amount and what you spent it on, and I'll try to understand where it should go.")
    }

    var onboardingComposerTryIt: String {
        localized("onboarding.composer.try_it", fallback: "Try making your first entry. Write, for example: 150 coffee")
    }

    var onboardingComposerSuccess: String {
        localized("onboarding.composer.success", fallback: "Good job! You're one step closer to keeping track of your finances.")
    }

    var onboardingComposerAmountDemoInput: String {
        localized("onboarding.composer.demo.amount", fallback: "150")
    }

    var onboardingComposerCategoryDemoInputs: [String] {
        localizedOptions(
            "onboarding.composer.demo.category",
            count: 4,
            fallback: ["150 coffee", "100000 salary", "4000 gas", "12000 shopping"]
        )
    }

    var streakHint: String {
        localized("home.streak_hint", fallback: "Today is already earned, just keep going")
    }

    var keepStreakHint: String {
        localized("home.keep_streak_hint", fallback: "One more entry helps keep the rhythm")
    }

    var holdToSay: String {
        localized("home.hold_to_say", fallback: "HOLD TO SAY")
    }

    var voiceInput: String {
        localized("home.voice_input", fallback: "Voice")
    }

    var inputFormatHint: String {
        localized("home.input_format_hint", fallback: "Format: 150 coffee")
    }

    var automaticCategoryHint: String {
        localized("home.automatic_category_hint", fallback: "Write how much you spent and on what")
    }

    var automaticIncomeCategoryHint: String {
        localized("home.automatic_income_category_hint", fallback: "Write how much you received and for what")
    }

    var autoCategoryTitle: String {
        localized("home.auto_category_title", fallback: "Auto-category")
    }

    func igguSavedTransactionToast(amount: String, category: String) -> String {
        formatted("home.iggu_saved_transaction_toast", fallback: "%@ %@, recorded", amount, category)
    }

    var quickCategories: String {
        localized("home.quick_categories", fallback: "Quick categories")
    }

    var quickInput: String {
        localized("settings.quick_input", fallback: "Quick input")
    }

    var keepCategoryPickerExpanded: String {
        localized("settings.keep_category_picker_expanded", fallback: "Do not hide category selection")
    }

    var keepCategoryPickerExpandedHint: String {
        localized("settings.keep_category_picker_expanded_hint", fallback: "Shows category buttons while entering a transaction")
    }

    var recentCategories: String {
        localized("home.recent_categories", fallback: "Recent categories")
    }

    var liveParser: String {
        localized("home.live_parser", fallback: "Live parser")
    }

    var generalCategory: String {
        localized("common.general", fallback: "General")
    }

    var composerSave: String {
        localized("home.composer_save", fallback: "Save entry")
    }

    var composerConfirmButtonTitles: [String] {
        [
            localized("home.composer_confirm_save", fallback: "Save"),
            localized("home.composer_confirm_record", fallback: "Record"),
            localized("home.composer_confirm_add_entry", fallback: "Add entry")
        ]
    }

    var previewConfirm: String {
        localized("common.confirm", fallback: "Confirm")
    }

    var incompleteEntryWarning: String {
        localized("home.incomplete_entry_warning", fallback: "Oops, looks like you did not enter enough information to save")
    }

    var save: String {
        localized("common.save", fallback: "Save")
    }

    var cancel: String {
        localized("common.cancel", fallback: "Cancel")
    }

    var back: String {
        localized("common.back", fallback: "Back")
    }

    var more: String {
        localized("common.more", fallback: "More")
    }

    var income: String {
        localized("common.income", fallback: "Income")
    }

    var expense: String {
        localized("common.expense", fallback: "Expense")
    }

    var add: String {
        localized("common.add", fallback: "Add")
    }

    var account: String {
        localized("common.account", fallback: "Account")
    }

    var all: String {
        localized("common.all", fallback: "All")
    }

    var analyze: String {
        localized("common.analyze", fallback: "Analyze")
    }

    var holdAndDrag: String {
        localized("common.hold_and_drag", fallback: "hold + drag")
    }

    var history: String {
        localized("common.history", fallback: "History")
    }

    var overview: String {
        localized("common.overview", fallback: "Overview")
    }

    var professionalAnalysis: String {
        localized("common.big_picture", fallback: "Big Picture")
    }

    var proAnalysis: String {
        localized("common.analysis", fallback: "Analysis")
    }

    var proCashFlowTitle: String {
        localized("pro.cash_flow_title", fallback: "Cash Flow")
    }

    var proCashFlowSubtitle: String {
        localized("pro.cash_flow_subtitle", fallback: "Are you in the black overall")
    }

    var proCategoriesTitle: String {
        localized("pro.categories_title", fallback: "Categories")
    }

    var proCategoriesSubtitle: String {
        localized("pro.categories_subtitle", fallback: "Here is where money slips away")
    }

    var proTimelineTitle: String {
        localized("pro.timeline_title", fallback: "Timeline")
    }

    var proTimelineSubtitle: String {
        localized("pro.timeline_subtitle", fallback: "Which days burn the most money")
    }

    var proComparisonTitle: String {
        localized("pro.comparison_title", fallback: "Comparison")
    }

    var proComparisonSubtitle: String {
        localized("pro.comparison_subtitle", fallback: "Are you getting worse or better")
    }

    var proBehaviorTitle: String {
        localized("pro.behavior_title", fallback: "Behavior")
    }

    var proBehaviorSubtitle: String {
        localized("pro.behavior_subtitle", fallback: "Control or just chaos")
    }

    var proTrendTitle: String {
        localized("pro.trend_title", fallback: "7 days / net")
    }

    var proCurrentPeriodTitle: String {
        localized("pro.current_period", fallback: "Current")
    }

    var proPreviousPeriodTitle: String {
        localized("pro.previous_period", fallback: "Previous")
    }

    var proTransactionsTitle: String {
        localized("pro.transactions_title", fallback: "Transactions")
    }

    var proActiveDaysTitle: String {
        localized("pro.active_days_title", fallback: "Active days")
    }

    var proFrequencyTitle: String {
        localized("pro.frequency_title", fallback: "Frequency")
    }

    var proControlTitle: String {
        localized("pro.control_title", fallback: "State")
    }

    var management: String {
        localized("common.management", fallback: "Manage")
    }

    var analytics: String {
        localized("common.analytics", fallback: "Analytics")
    }

    var cashFlow: String {
        localized("common.cash_flow", fallback: "Cash Flow")
    }

    var categories: String {
        localized("common.categories", fallback: "Categories")
    }

    var charts: String {
        localized("common.charts", fallback: "Charts")
    }

    var character: String {
        localized("common.character", fallback: "Character")
    }

    var settings: String {
        AppLocalizer.localized("settings.title", language: appLanguage, fallback: "Settings")
    }

    var mainMenu: String {
        localized("common.main_menu", fallback: "Main menu")
    }

    var wallets: String {
        localized("common.wallets", fallback: "Wallets")
    }

    var budgets: String {
        localized("common.budgets", fallback: "Budgets")
    }

    var balance: String {
        localized("common.balance", fallback: "Balance")
    }

    var accounts: String {
        localized("common.accounts", fallback: "Accounts")
    }

    var allAccounts: String {
        localized("common.all_accounts", fallback: "All accounts")
    }

    func localizedAccountName(_ account: Account) -> String {
        guard account.isSystem, isDefaultSystemAccountName(account) else {
            return account.name
        }

        switch account.code {
        case Account.mainID:
            return localized("account.system.main", fallback: "Main")
        case Account.extraID:
            return localized("account.system.extra", fallback: "Extra")
        case Account.reserveID:
            return localized("account.system.reserve", fallback: "Reserve")
        default:
            return account.name
        }
    }

    private func isDefaultSystemAccountName(_ account: Account) -> Bool {
        defaultSystemAccountNames(for: account.code)
            .contains(account.name.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func defaultSystemAccountNames(for code: String) -> Set<String> {
        switch code {
        case Account.mainID:
            return ["Основной", "Main", "Principal", "Hauptkonto", "Compte principal", "主账户", "メイン", "기본", "หลัก"]
        case Account.extraID:
            return ["Дополнительный", "Extra", "Additional", "Adicional", "Zusätzlich", "Supplémentaire", "额外", "追加", "추가", "เสริม"]
        case Account.reserveID:
            return ["Запасной", "Reserve", "Backup", "Reserva", "Réserve", "储备", "予備", "예비", "สำรอง"]
        default:
            return []
        }
    }

    var addAccount: String {
        localized("common.add", fallback: "Add")
    }

    var languageSection: String {
        AppLocalizer.localized("settings.language.section", language: appLanguage, fallback: "Language")
    }

    var languageSettingsTitle: String {
        AppLocalizer.localized("settings.language.title", language: appLanguage, fallback: "Language")
    }

    var theme: String {
        AppLocalizer.localized("settings.theme.title", language: appLanguage, fallback: "Theme")
    }

    var systemTheme: String {
        AppLocalizer.localized("settings.theme.system", language: appLanguage, fallback: "System")
    }

    var lightTheme: String {
        AppLocalizer.localized("settings.theme.light", language: appLanguage, fallback: "Light")
    }

    var darkTheme: String {
        AppLocalizer.localized("settings.theme.dark", language: appLanguage, fallback: "Dark")
    }

    var accountSection: String {
        localized("common.account", fallback: "Account")
    }

    var accountLogin: String {
        localized("account.login", fallback: "Log in")
    }

    var accountCreate: String {
        localized("account.create", fallback: "Create")
    }

    var accountCreateAccount: String {
        localized("account.create_account", fallback: "Create Account")
    }

    var accountLoginHint: String {
        localized("account.login_hint", fallback: "Log in to enable backup and sync.")
    }

    var accountCreateHint: String {
        localized("account.create_hint", fallback: "Create an account to enable backup and sync.")
    }

    var accountEmailPlaceholder: String {
        localized("account.email", fallback: "Email")
    }

    var accountPasswordPlaceholder: String {
        localized("account.password", fallback: "Password")
    }

    var accountConfirmPasswordPlaceholder: String {
        localized("account.confirm_password", fallback: "Confirm Password")
    }

    var accountSupabaseNotConfigured: String {
        localized("account.supabase_not_configured", fallback: "Supabase is not configured.")
    }

    var accountSignedInFallback: String {
        localized("account.signed_in", fallback: "Signed in")
    }

    var accountCreatedLabel: String {
        localized("account.created", fallback: "Created")
    }

    var accountBackupLabel: String {
        localized("account.backup", fallback: "Backup")
    }

    var accountEnabled: String {
        localized("account.enabled", fallback: "Enabled")
    }

    var accountDisabled: String {
        localized("account.disabled", fallback: "Disabled")
    }

    var accountChangeEmail: String {
        localized("account.change_email", fallback: "Change Email")
    }

    var accountUpdateEmail: String {
        localized("account.update_email", fallback: "Update Email")
    }

    var accountChangePassword: String {
        localized("account.change_password", fallback: "Change Password")
    }

    var accountNewPasswordPlaceholder: String {
        localized("account.new_password", fallback: "New Password")
    }

    var accountUpdatePassword: String {
        localized("account.update_password", fallback: "Update Password")
    }

    var accountSync: String {
        localized("account.sync", fallback: "Sync")
    }

    var accountSyncNow: String {
        localized("account.sync_now", fallback: "Sync Now")
    }

    var accountSyncing: String {
        localized("account.syncing", fallback: "Syncing...")
    }

    var accountLogOut: String {
        localized("account.log_out", fallback: "Log Out")
    }

    var accountDeleteAccount: String {
        localized("account.delete_account", fallback: "Delete Account")
    }

    var accountDeletePromptTitle: String {
        localized("account.delete_prompt_title", fallback: "Delete account?")
    }

    var accountDeletePromptMessage: String {
        localized("account.delete_prompt_message", fallback: "Your Iggu account will be deleted. Local data on this device will stay here.")
    }

    var accountEmailUpdateRequested: String {
        localized("account.email_update_requested", fallback: "Email update requested.")
    }

    var accountEmailUpdateFailed: String {
        localized("account.email_update_failed", fallback: "Could not update email. Please try again.")
    }

    var accountPasswordUpdated: String {
        localized("account.password_updated", fallback: "Password updated.")
    }

    var accountPasswordUpdateFailed: String {
        localized("account.password_update_failed", fallback: "Could not update password. Please try again.")
    }

    var accountDeleteFailed: String {
        localized("account.delete_failed", fallback: "Could not delete account. Please try again.")
    }

    var accountPasswordMinLengthHint: String {
        localized("account.password_min_length", fallback: "Password must be at least 6 characters.")
    }

    var accountReadyMessage: String {
        localized("account.ready", fallback: "Account is ready.")
    }

    var accountCreateFailedFallback: String {
        localized("account.create_failed", fallback: "Could not create account. Please try again.")
    }

    var accountLoginFailedFallback: String {
        localized("account.login_failed", fallback: "Could not log in. Please try again.")
    }

    func authErrorMessage(_ error: AuthService.AuthDisplayError) -> String {
        switch error {
        case .emailConfirmationRequired:
            return localized("account.error.email_confirmation_required", fallback: "Account created. Check your email to confirm it. After confirmation, return here, switch to Log in, and enter the same email and password.")
        case .incompleteResponse:
            return localized("account.error.incomplete_response", fallback: "Authentication response was incomplete. Please try again.")
        case .invalidCredentials:
            return localized("account.error.invalid_credentials", fallback: "Email or password is incorrect. If you do not have an account yet, switch to Create.")
        case .accountExists:
            return localized("account.error.account_exists", fallback: "An account with this email already exists. Switch to Log in.")
        case .weakPassword:
            return localized("account.error.weak_password", fallback: "Password is too short. Use at least 6 characters.")
        case .invalidEmail:
            return localized("account.error.invalid_email", fallback: "Enter a valid email address.")
        case .signupDisabled:
            return localized("account.error.signup_disabled", fallback: "Account creation is disabled for this Supabase project.")
        case .tooManyAttempts:
            return localized("account.error.too_many_attempts", fallback: "Too many attempts. Please wait a moment and try again.")
        case .network:
            return localized("account.error.network", fallback: "Network error. Check your connection and try again.")
        case .createFailed:
            return accountCreateFailedFallback
        case .loginFailed:
            return accountLoginFailedFallback
        }
    }

    var streakStyleSection: String {
        localized("settings.streak_style", fallback: "Streak style")
    }

    var adminSection: String {
        localized("settings.admin.section", fallback: "Temporary")
    }

    var adminMode: String {
        localized("settings.admin.open_all_cards", fallback: "Open all cards")
    }

    var adminModeHint: String {
        localized("settings.admin.open_all_cards_hint", fallback: "Temporarily unlocks every card in Big Picture")
    }

    var mockData: String {
        localized("settings.mock_data", fallback: "Mock-up data")
    }

    var mockDataHint: String {
        localized("settings.mock_data_hint", fallback: "On: demo data. Off: empty app like a first launch")
    }

    var quickEntryAutoOpen: String {
        localized("settings.quick_entry_auto_open", fallback: "Quick entry")
    }

    var quickEntryAutoOpenHint: String {
        localized("settings.quick_entry_auto_open_hint", fallback: "If enabled, the quick entry form will open when the app starts.")
    }

    var appleAccount: String {
        localized("settings.apple_account", fallback: "Apple Account")
    }

    var signInSoon: String {
        localized("settings.sign_in_soon", fallback: "Sign in soon")
    }

    var currency: String {
        localized("common.currency", fallback: "Currency")
    }

    var mainCurrency: String {
        AppLocalizer.localized("settings.currency.main", language: appLanguage, fallback: "Main currency")
    }

    var activeCurrencies: String {
        AppLocalizer.localized("settings.currency.active", language: appLanguage, fallback: "Active currencies")
    }

    var activeCurrenciesHint: String {
        AppLocalizer.localized("settings.currency.active_hint", language: appLanguage, fallback: "These currencies will be available while entering transactions")
    }

    var activeCurrenciesLimitHint: String {
        AppLocalizer.localized("settings.currency.active_limit_hint", language: appLanguage, fallback: "Choose up to 3 currencies")
    }

    var reminders: String {
        AppLocalizer.localized("settings.reminders", language: appLanguage, fallback: "Reminders")
    }

    var exchangeRateCreditsTitle: String {
        AppLocalizer.localized("settings.exchange_rates.title", language: appLanguage, fallback: "Exchange rates")
    }

    var exchangeRateCreditsBody: String {
        AppLocalizer.localized("settings.exchange_rates.body", language: appLanguage, fallback: "Fiat exchange rates in the app are provided by ExchangeRate-API, and USDT rates are supplemented via Coinbase. All values are for informational use.")
    }

    var exchangeRateCreditsLinkLabel: String {
        AppLocalizer.localized("settings.exchange_rates.link", language: appLanguage, fallback: "Rates By Exchange Rate API")
    }

    var exchangeRateCreditsTermsLabel: String {
        AppLocalizer.localized("settings.exchange_rates.terms", language: appLanguage, fallback: "Terms of use")
    }

    var coinbaseCreditsLinkLabel: String {
        AppLocalizer.localized("settings.exchange_rates.coinbase", language: appLanguage, fallback: "Coinbase Data API")
    }

    var timezone: String {
        AppLocalizer.localized("settings.timezone", language: appLanguage, fallback: "Timezone")
    }

    var onboardingSection: String {
        AppLocalizer.localized("settings.onboarding.section", language: appLanguage, fallback: "Onboarding")
    }

    var replayOnboarding: String {
        AppLocalizer.localized("settings.onboarding.replay", language: appLanguage, fallback: "Replay onboarding")
    }

    var replayOnboardingHint: String {
        AppLocalizer.localized("settings.onboarding.replay_hint", language: appLanguage, fallback: "Clears onboarding progress so tutorial hints can be shown again")
    }

    var privacyPolicy: String {
        AppLocalizer.localized("settings.privacy_policy", language: appLanguage, fallback: "Privacy Policy")
    }

    var igguLabel: String {
        localized("common.iggu", fallback: "Iggu")
    }

    var addCategory: String {
        localized("settings.add_category", fallback: "Add category")
    }

    var editCategory: String {
        localized("settings.edit_category", fallback: "Edit category")
    }

    var categoryName: String {
        localized("common.name", fallback: "Name")
    }

    var categoryIcon: String {
        localized("common.icon", fallback: "Icon")
    }

    var categoryColor: String {
        localized("common.color", fallback: "Color")
    }

    var saveCategory: String {
        localized("settings.save_category", fallback: "Save category")
    }

    var selectTimezone: String {
        localized("settings.select_timezone", fallback: "Choose timezone")
    }

    var on: String {
        localized("common.on", fallback: "On")
    }

    var off: String {
        localized("common.off", fallback: "Off")
    }

    var transaction: String {
        localized("common.transaction", fallback: "Transaction")
    }

    var overviewPlaceholder: String {
        localized("overview.placeholder", fallback: "A quick money summary will appear here.")
    }

    var cashFlowPlaceholder: String {
        localized("overview.cash_flow_placeholder", fallback: "Daily and weekly cash flow will come next.")
    }

    var categoriesPlaceholder: String {
        localized("overview.categories_placeholder", fallback: "Expense and income categories will live here.")
    }

    func localizedCategoryName(_ rawName: String) -> String {
        switch rawName.lowercased() {
        case "food", "еда", "อาหาร":
            return localized("category.food", fallback: "Food")
        case "transport", "транспорт", "การเดินทาง":
            return localized("category.transport", fallback: "Transport")
        case "salary", "зарплата", "เงินเดือน":
            return localized("category.salary", fallback: "Salary")
        case "subscriptions", "подписки", "การสมัครสมาชิก":
            return localized("category.subscriptions", fallback: "Subscriptions")
        case "shopping", "покупки", "ช้อปปิ้ง":
            return localized("category.shopping", fallback: "Shopping")
        case "coffee", "кофе", "กาแฟ":
            return localized("category.coffee", fallback: "Coffee")
        case "housing", "home", "жилье", "ที่อยู่อาศัย":
            return localized("category.housing", fallback: "Housing")
        case "utilities", "коммуналка", "ค่าสาธารณูปโภค":
            return localized("category.utilities", fallback: "Utilities")
        case "health", "здоровье", "สุขภาพ":
            return localized("category.health", fallback: "Health")
        case "entertainment", "развлечения", "ความบันเทิง":
            return localized("category.entertainment", fallback: "Entertainment")
        case "education", "обучение", "การศึกษา":
            return localized("category.education", fallback: "Education")
        case "freelance", "фриланс", "ฟรีแลนซ์":
            return localized("category.freelance", fallback: "Freelance")
        case "gift", "gifts", "подарки", "ของขวัญ":
            return localized("category.gift", fallback: "Gift")
        case "other", "general", "другое", "อื่นๆ":
            return localized("category.other", fallback: "Other")
        default:
            return rawName
        }
    }

    var chartsPlaceholder: String {
        localized("overview.charts_placeholder", fallback: "Charts stay as a prepared MVP screen for now.")
    }

    var characterPlaceholder: String {
        localized("overview.character_placeholder", fallback: "A home for the finance character and its tips.")
    }

    var currentCashFlow: String {
        localized("overview.current_cash_flow", fallback: "Total")
    }

    var currentPeriod: String {
        localized("overview.current_period", fallback: "This month")
    }

    var yourStreak: String {
        localized("overview.your_streak", fallback: "Your streak")
    }

    var keepYourStreak: String {
        localized("overview.keep_streak", fallback: "KEEP STREAK")
    }

    var streakMotivation: String {
        localized("overview.streak_motivation", fallback: "stay in control")
    }

    func streakRewardHint(_ remaining: Int) -> String {
        remaining > 0
            ? formatted("overview.streak_reward_remaining", fallback: "%d more for bonus", remaining)
            : localized("overview.streak_reward_unlocked", fallback: "Bonus unlocked")
    }

    func entriesToday(_ count: Int, goal: Int) -> String {
        switch count {
        case 1: return localized("overview.entries_today.1", fallback: "Started 👍")
        case 2: return localized("overview.entries_today.2", fallback: "Already better")
        case 3: return localized("overview.entries_today.3", fallback: "Good control 🔥")
        case 4: return localized("overview.entries_today.4", fallback: "Clean work")
        case 5...: return localized("overview.entries_today.5plus", fallback: "Expenses are afraid of you!")
        default: return localized("overview.entries_today.0", fallback: "No entries yet")
        }
    }

    func entriesRemaining(_ remaining: Int) -> String {
        remaining > 0
            ? formatted("overview.entries_remaining", fallback: "%d more for compliment", remaining)
            : localized("overview.entries_ready", fallback: "Compliment ready")
    }

    var composerPlaceholderExamples: [String] {
        localizedOptions(
            "home.composer_placeholder_examples",
            count: 4,
            fallback: ["150 coffee", "4590 gas", "399 netflix", "150000 salary"]
        )
    }

    func weekdayShort(_ weekday: Int) -> String {
        let weekdays = localizedOptions(
            "common.weekday_short",
            count: 7,
            fallback: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        )
        return weekdays[max(min(weekday - 2, weekdays.count - 1), 0)]
    }

    func homeInsight(_ rawValue: String) -> String {
        switch rawValue {
        case "Streak on track":
            return localized("home.insight.streak_on_track", fallback: "Streak on track")
        case "Type amount first":
            return typeAmountFirstMessage
        case "Expense captured":
            return localized("home.insight.expense_captured", fallback: "Expense captured")
        case "Income logged":
            return localized("home.insight.income_logged", fallback: "Income logged")
        case "Записано":
            return localized("home.insight.saved", fallback: "Saved")
        case "Норм 👍":
            return localized("home.insight.nice", fallback: "Nice 👍")
        case "Хороший контроль 🔥":
            return homeFeedbackMessage(todayCount: 2, earnedToday: false, streakCount: 0)
        case "Ты начинаешь управлять 💪":
            return homeFeedbackMessage(todayCount: 4, earnedToday: false, streakCount: 0)
        case "Полный контроль 💎":
            return homeFeedbackMessage(todayCount: 5, earnedToday: false, streakCount: 0)
        case "Ты держишься 💪":
            return homeFeedbackMessage(todayCount: 1, earnedToday: true, streakCount: 2)
        default:
            return rawValue
        }
    }

    func transactionKind(_ kind: QuickTransactionKind) -> String {
        switch kind {
        case .expense: return expense
        case .income: return income
        }
    }

    func daySummary(expense expenseAmount: String, income incomeAmount: String) -> String {
        "\(expense) \(expenseAmount) • \(income) \(incomeAmount)"
    }

    var localeIdentifier: String {
        appLanguage.localeIdentifier
    }

    var historyEmptyTitle: String {
        localized("history.empty_title", fallback: "Nothing here yet")
    }

    var historyEmptySubtitle: String {
        localized("history.empty_subtitle", fallback: "Log your spending and income, and your money history will show up here.")
    }

    var historyRecentDaysFilterTitle: String {
        localized("history.recent_days_filter", fallback: "Last 30 days")
    }

    var editAction: String {
        localized("common.edit", fallback: "Edit")
    }

    var deleteAction: String {
        localized("common.delete", fallback: "Delete")
    }

    var undoAction: String {
        localized("common.undo", fallback: "Undo")
    }

    func undoDeletionSubtitle(_ title: String) -> String {
        formatted("history.undo_deletion_subtitle", fallback: "\"%@\" can be restored", title)
    }

    func fallbackTransactionTitle(for type: TransactionType) -> String {
        switch type {
        case .income:
            return income
        case .expense:
            return transaction
        }
    }

    var editTransactionTitle: String {
        localized("history.edit_transaction", fallback: "Edit Transaction")
    }

    var amountPlaceholder: String {
        localized("common.amount", fallback: "Amount")
    }

    var notePlaceholder: String {
        localized("common.note", fallback: "Note")
    }

    var changeTime: String {
        localized("common.change_time", fallback: "Change time")
    }

    var cancelTimeChanges: String {
        localized("common.cancel_time_changes", fallback: "Cancel changes")
    }

    var categoryTitle: String {
        localized("common.category", fallback: "Category")
    }

    var typeAmountFirstMessage: String {
        localized("home.type_amount_first", fallback: "Type amount first")
    }

    func homeFeedbackMessage(todayCount: Int, earnedToday: Bool, streakCount: Int) -> String {
        switch todayCount {
        case 1:
            if earnedToday && streakCount > 1 {
                return localized("home.feedback.holding_up", fallback: "You are holding up 💪")
            }

            return localized("home.feedback.nice", fallback: "Nice 👍")
        case 2...3:
            return localized("home.feedback.good_control", fallback: "Good control 🔥")
        case 4:
            return localized("home.feedback.taking_control", fallback: "You are taking control 💪")
        default:
            return localized("home.feedback.full_control", fallback: "Full control 💎")
        }
    }

    func notificationTitle(_ kind: AppNotificationKind, seed: Int = 0, streakCount: Int = 0) -> String {
        let variant = notificationVariant(for: kind, seed: seed)

        switch kind {
        case .dailySave:
            return localized("notification.daily_save.title.\(variant)", fallback: "Money already moved")
        case .latePressure:
            return formatted("notification.late_pressure.title.\(variant)", fallback: "%d days in a row", streakCount)
        case .recoveryDaily:
            return localized("notification.recovery_daily.title.\(variant)", fallback: "Start light")
        case .recoveryLate:
            return localized("notification.recovery_late.title.\(variant)", fallback: "Still time today")
        case .inactiveDaily:
            return localized("notification.inactive_daily.title.\(variant)", fallback: "Long time no see")
        case .inactiveLate:
            return localized("notification.inactive_late.title.\(variant)", fallback: "Still time today")
        case .winProgress:
            return localized("notification.win_progress.title", fallback: "That counts")
        }
    }

    func notificationBody(_ kind: AppNotificationKind, seed: Int, streakCount: Int = 0) -> String {
        let variant = notificationVariant(for: kind, seed: seed)

        switch kind {
        case .dailySave:
            return localized("notification.daily_save.body.\(variant)", fallback: "One entry is enough")
        case .latePressure:
            return formatted("notification.late_pressure.body.\(variant)", fallback: "One entry keeps your streak alive.", streakCount)
        case .recoveryDaily:
            return localized("notification.recovery_daily.body.\(variant)", fallback: "One entry is enough today.")
        case .recoveryLate:
            return localized("notification.recovery_late.body.\(variant)", fallback: "One entry is better than nothing.")
        case .inactiveDaily:
            return localized("notification.inactive_daily.body.\(variant)", fallback: "Come back and log one expense.")
        case .inactiveLate:
            return localized("notification.inactive_late.body.\(variant)", fallback: "One entry and today counts.")
        case .winProgress:
            return ""
        }
    }

    private func notificationVariant(for kind: AppNotificationKind, seed: Int) -> Int {
        let count: Int
        switch kind {
        case .dailySave, .latePressure, .recoveryDaily, .recoveryLate, .inactiveDaily, .inactiveLate:
            count = 10
        case .winProgress:
            count = 1
        }
        let index = abs(seed) % count
        return index + 1
    }

    func winProgressBody(_ event: AppNotificationWinEvent) -> String {
        switch event {
        case let .streak(days):
            switch days {
            case 3:
                return localized("notification.win_progress.streak_3", fallback: "3 days in a row. Not random anymore")
            case 7:
                return localized("notification.win_progress.streak_7", fallback: "7 days. You are actually building control")
            case 14:
                return localized("notification.win_progress.streak_14", fallback: "14 days. This is starting to look like a system")
            case 30:
                return localized("notification.win_progress.streak_30", fallback: "30 days. This is a real routine now")
            default:
                return formatted("notification.win_progress.streak_default", fallback: "%d days in a row. That counts", days)
            }
        case .threeEntriesToday:
            return localized("notification.win_progress.three_entries_today", fallback: "Strong day today")
        case .threeActiveDaysInSeven:
            return localized("notification.win_progress.three_active_days", fallback: "This is starting to look like a system")
        }
    }
}

extension AppCopy {
    var yourBigPicture: String {
        localized("big_picture.title", fallback: "Your Big Picture")
    }

    var bigPictureLoadingText: String {
        localized("big_picture.loading", fallback: "One second, assembling Your Big Picture")
    }

    var customizeWidgetsTitle: String {
        localized("common.edit", fallback: "Edit")
    }

    var bigPictureEditHint: String {
        localized("big_picture.edit_hint", fallback: "Long press to move. Corner button changes size.")
    }

    var doneTitle: String {
        localized("common.done", fallback: "Done")
    }

    var characterPulseTitle: String {
        localized("big_picture.iggu_rating", fallback: "Iggu Rating")
    }

    var igguRatingIntroText: String {
        localized("big_picture.iggu_rating_intro", fallback: "Log every day to understand where your money is going")
    }

    var disciplineTitle: String {
        localized("big_picture.discipline", fallback: "Discipline")
    }

    var spendTodayTitle: String {
        localized("big_picture.spent_today", fallback: "Spent Today")
    }

    var topCategoriesPulseTitle: String {
        localized("big_picture.top_category", fallback: "Top Category")
    }

    var patternDayTitle: String {
        localized("big_picture.pattern", fallback: "Pattern")
    }

    var comparisonTitle: String {
        localized("big_picture.comparison", fallback: "Comparison")
    }

    var activityTitle: String {
        localized("big_picture.entries_today", fallback: "Entries Today")
    }

    var activeDaysTitle: String {
        localized("big_picture.active_days", fallback: "Active Days")
    }

    var stabilityTitle: String {
        localized("big_picture.stability", fallback: "Stability")
    }

    var behaviorTrendTitle: String {
        localized("big_picture.behavior_trend", fallback: "Behavior Trend")
    }

    var monthCashFlowTitle: String {
        localized("big_picture.monthly_cash_flow", fallback: "Cash Flow 35 Days")
    }

    var monthIncomeTitle: String {
        localized("common.income", fallback: "Income")
    }

    var monthExpenseTitle: String {
        localized("common.expense", fallback: "Expense")
    }

    var monthBalanceTitle: String {
        localized("big_picture.cash_flow", fallback: "Cash Flow")
    }

    var streakPulseTitle: String {
        localized("big_picture.streak", fallback: "Streak")
    }

    func characterPulseText(_ state: BigPictureCharacterState) -> String {
        switch state {
        case .flyingAway: return stateText("big_picture.character.flying_away", fallback: "You're drifting")
        case .gatherUp: return stateText("big_picture.character.gather_up", fallback: "Pull it together")
        case .okay: return stateText("big_picture.character.okay", fallback: "You're holding up")
        case .underControl: return stateText("big_picture.character.under_control", fallback: "Under control")
        case .master: return stateText("big_picture.character.master", fallback: "You're driving")
        }
    }

    var bigPictureScoreTitle: String {
        localized("big_picture.score", fallback: "Score")
    }

    func bigPictureScoreText(_ score: Int) -> String {
        "\(score)/100"
    }

    func burnRateText(_ state: BigPictureBurnState) -> String {
        switch state {
        case .quiet: return stateText("big_picture.burn.quiet", fallback: "Level: soft")
        case .warming: return stateText("big_picture.burn.warming", fallback: "Level: steady")
        case .tooFast: return stateText("big_picture.burn.too_fast", fallback: "You're growing")
        }
    }

    func spendTodayText(_ state: BigPictureSpendState) -> String {
        switch state {
        case .calm: return stateText("big_picture.spend.calm", fallback: "Calm day")
        case .normal: return stateText("big_picture.spend.normal", fallback: "Under control")
        case .hot: return stateText("big_picture.spend.hot", fallback: "Heavy day")
        }
    }

    func alertText(_ state: BigPictureAlertState) -> String {
        switch state {
        case .coffee: return stateText("big_picture.alert.coffee", fallback: "Coffee won again")
        case .speed: return stateText("big_picture.alert.speed", fallback: "You're speeding today")
        case .tinyExpenses: return stateText("big_picture.alert.tiny_expenses", fallback: "Too much small stuff")
        case .steady: return stateText("big_picture.alert.steady", fallback: "You're holding up")
        }
    }

    func vsYesterdayText(_ state: BigPictureCompareState) -> String {
        switch state {
        case .better: return stateText("big_picture.vs_yesterday.better", fallback: "Less than yesterday")
        case .same: return stateText("big_picture.vs_yesterday.same", fallback: "Same as yesterday")
        case .worse: return stateText("big_picture.vs_yesterday.worse", fallback: "More than yesterday")
        }
    }

    func activityText(_ state: BigPictureActivityLevel) -> String {
        switch state {
        case .calm: return stateText("big_picture.activity.calm", fallback: "Still low")
        case .steady: return stateText("big_picture.activity.steady", fallback: "Doing okay")
        case .strong: return stateText("big_picture.activity.strong", fallback: "Very active")
        }
    }

    func monthCashFlowText(_ state: BigPictureMonthCashFlowState) -> String {
        switch state {
        case .positive: return stateText("big_picture.month_cash_flow.positive", fallback: "Still positive")
        case .balanced: return stateText("big_picture.month_cash_flow.balanced", fallback: "Almost flat")
        case .negative: return stateText("big_picture.month_cash_flow.negative", fallback: "35 days negative")
        }
    }

    func streakPulseText(_ state: BigPictureStreakState) -> String {
        switch state {
        case .risk: return stateText("big_picture.streak_pulse.risk", fallback: "1 entry to save it")
        case .holding, .habit: return stateText("big_picture.streak_pulse.saved", fallback: "streak saved")
        }
    }

    func disciplineValue(_ state: BigPictureDisciplineState) -> String {
        switch state {
        case .weak: return stateText("big_picture.discipline_value.weak", fallback: "weak")
        case .normal: return stateText("big_picture.discipline_value.normal", fallback: "normal")
        case .strong: return stateText("big_picture.discipline_value.strong", fallback: "strong")
        }
    }

    func disciplineText(_ state: BigPictureDisciplineState) -> String {
        switch state {
        case .weak: return stateText("big_picture.discipline_text.weak", fallback: "Still weak")
        case .normal: return stateText("big_picture.discipline_text.normal", fallback: "Rhythm is building")
        case .strong: return stateText("big_picture.discipline_text.strong", fallback: "Habit is steady")
        }
    }

    func stabilityValue(_ activeDaysCount: Int) -> String {
        formatted("big_picture.stability_value", fallback: "%d of 6 days", activeDaysCount)
    }

    func stabilityText(_ state: BigPictureStabilityState) -> String {
        switch state {
        case .weak: return stateText("big_picture.stability_text.weak", fallback: "Few 2+ days")
        case .close: return stateText("big_picture.stability_text.close", fallback: "Rhythm is better")
        case .holding: return stateText("big_picture.stability_text.holding", fallback: "Almost every day is 2+")
        }
    }

    func activeDaysValue(_ streak: Int) -> String {
        let remainder10 = streak % 10
        let remainder100 = streak % 100
        let suffix: String

        if appLanguage.copyLanguage == .russian {
            if remainder10 == 1, remainder100 != 11 {
                suffix = localized("common.day.one", fallback: "день")
            } else if (2...4).contains(remainder10), !(12...14).contains(remainder100) {
                suffix = localized("common.day.few", fallback: "дня")
            } else {
                suffix = localized("common.day.many", fallback: "дней")
            }
        } else if streak == 1 {
            suffix = localized("common.day.one", fallback: "day")
        } else {
            suffix = localized("common.day.many", fallback: "days")
        }

        return formatted("big_picture.active_days_value", fallback: "%d %@ in a row", streak, suffix)
    }

    func activeDaysText(_ state: BigPictureActiveDaysState) -> String {
        switch state {
        case .starting: return stateText("big_picture.active_days_text.starting", fallback: "No 2+ streak yet")
        case .building: return stateText("big_picture.active_days_text.building", fallback: "2+ streak started")
        case .controlling: return stateText("big_picture.active_days_text.controlling", fallback: "Strong streak")
        }
    }

    func patternText(_ state: BigPicturePatternState) -> String {
        switch state {
        case .morning: return stateText("big_picture.pattern.morning", fallback: "Mostly morning")
        case .afternoon: return stateText("big_picture.pattern.afternoon", fallback: "Mostly afternoon")
        case .evening: return stateText("big_picture.pattern.evening", fallback: "Mostly evening")
        case .night: return stateText("big_picture.pattern.night", fallback: "Mostly night")
        }
    }

    func trendText(_ state: BigPictureTrendState) -> String {
        switch state {
        case .improving: return stateText("big_picture.trend.improving", fallback: "Logging more often")
        case .stable: return stateText("big_picture.trend.stable", fallback: "Keeping the pace")
        case .rising: return stateText("big_picture.trend.rising", fallback: "Your rhythm dipped")
        }
    }

    func bigPictureStreakDetail(_ streakCount: Int) -> String {
        activeDaysValue(streakCount)
    }
}

final class SettingsViewModel: ObservableObject {
    static let maxActiveCurrencies = 3
    static let supportedCurrencies = [
        "USD", "EUR", "GBP", "JPY", "CNY", "THB", "RUB", "VND", "USDT", "AUD",
        "CAD", "CHF", "SGD", "HKD", "NZD", "AED", "SAR", "QAR", "KWD", "BHD",
        "OMR", "JOD", "ILS", "TRY", "INR", "KRW", "TWD", "MYR", "IDR", "PHP",
        "PKR", "BDT", "LKR", "NPR", "KZT", "UZS", "GEL", "AMD", "AZN", "UAH",
        "PLN", "CZK", "HUF", "RON", "BGN", "RSD", "HRK", "DKK", "NOK", "SEK",
        "ZAR", "EGP", "MAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "NGN"
    ]
    static let defaultActiveCurrencies = ["USD"]

    let availableLanguages = AppLanguage.allCases
    let supportedCurrencies = SettingsViewModel.supportedCurrencies
    let categoryIcons = [
        "fork.knife",
        "car.fill",
        "house.fill",
        "cart.fill",
        "bag.fill",
        "bolt.fill",
        "heart.fill",
        "gift.fill",
        "creditcard.fill",
        "airplane",
        "graduationcap.fill",
        "dollarsign.circle.fill",
        "briefcase.fill",
        "gamecontroller.fill",
        "sparkles",
        "cup.and.saucer.fill",
        "takeoutbag.and.cup.and.straw.fill",
        "figure.walk",
        "bicycle",
        "tram.fill",
        "ferry.fill",
        "bolt.car.fill",
        "bed.double.fill",
        "building.2.fill",
        "lightbulb.fill",
        "wifi",
        "phone.fill",
        "cross.case.fill",
        "pills.fill",
        "stethoscope",
        "film.fill",
        "ticket.fill",
        "music.note",
        "book.fill",
        "pencil.and.ruler.fill",
        "laptopcomputer",
        "tshirt.fill",
        "shoe.2.fill",
        "bag.badge.plus",
        "giftcard.fill",
        "banknote.fill",
        "creditcard.and.123",
        "dumbbell.fill",
        "pawprint.fill",
        "leaf.fill",
        "camera.fill",
        "scissors",
        "paintpalette.fill",
        "wrench.and.screwdriver.fill",
        "cart.badge.plus",
        "fork.knife.circle.fill",
        "birthday.cake.fill",
        "popcorn.fill",
        "wineglass.fill"
    ]
    let categoryColors = [
        "#2A9D8F",
        "#F4A261",
        "#E76F51",
        "#E63946",
        "#457B9D",
        "#6D597A",
        "#3A86FF",
        "#06D6A0",
        "#FFBE0B",
        "#FB5607"
    ]
    let timezones = TimeZone.knownTimeZoneIdentifiers.sorted()

    init(container: DependencyContainer, currentLanguage: AppLanguage) {
        _ = container
        _ = currentLanguage
    }
}
