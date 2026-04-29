import Foundation

enum AppLocalizer {
    static func localized(
        _ key: String,
        language: AppLanguage,
        fallback: String
    ) -> String {
        if let languageBundle = bundle(for: language) {
            let localized = NSLocalizedString(key, tableName: "Localizable", bundle: languageBundle, value: fallback, comment: "")
            if localized != key {
                return localized
            }
        }

        if language != .english, let englishBundle = bundle(for: .english) {
            let localized = NSLocalizedString(key, tableName: "Localizable", bundle: englishBundle, value: fallback, comment: "")
            if localized != key {
                return localized
            }
        }

        return fallback
    }

    static func formatted(
        _ key: String,
        language: AppLanguage,
        fallback: String,
        _ arguments: CVarArg...
    ) -> String {
        let template = localized(key, language: language, fallback: fallback)
        guard arguments.isEmpty == false else { return template }
        return String(format: template, locale: Locale(identifier: language.localeIdentifier), arguments: arguments)
    }

    private static func bundle(for language: AppLanguage) -> Bundle? {
        guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj") else {
            return nil
        }

        return Bundle(path: path)
    }
}
