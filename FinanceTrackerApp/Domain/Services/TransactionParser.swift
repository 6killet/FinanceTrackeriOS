import Foundation

struct TransactionParsingResult {
    let type: TransactionType
    let amount: Decimal
    let note: String
    let detectedCurrencyCode: String?
    let matchedCategory: Category?
    let suggestedCategory: Category?
    let learnedAliasCandidates: [String]

    var previewCategory: Category? {
        matchedCategory ?? suggestedCategory
    }
}

struct TransactionParser {
    private static let amountRegex = try? NSRegularExpression(pattern: #"\d+(?:[.,]\d+)?"#)

    func parse(
        input: String,
        type: TransactionType,
        categories: [Category],
        learnedAliases: [CategoryAlias]
    ) -> TransactionParsingResult? {
        let trimmedInput = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedInput.isEmpty == false else { return nil }

        guard
            let regex = Self.amountRegex,
            let match = regex.firstMatch(
                in: trimmedInput,
                range: NSRange(trimmedInput.startIndex..., in: trimmedInput)
            ),
            let amountRange = Range(match.range, in: trimmedInput)
        else {
            return nil
        }

        let amountString = trimmedInput[amountRange].replacingOccurrences(of: ",", with: ".")
        guard let amount = Decimal(string: String(amountString)), amount > 0 else {
            return nil
        }

        var note = trimmedInput
        note.removeSubrange(amountRange)
        note = note.trimmingCharacters(in: .whitespacesAndNewlines)

        let currencyCandidates = aliasCandidates(from: note)
        let detectedCurrencyCode = matchCurrencyCode(from: currencyCandidates)
        note = removingCurrencyAliases(from: note, currencyCode: detectedCurrencyCode)

        let normalizedNote = note.normalizedAliasPhrase()
        let learnedAliasCandidates = aliasCandidates(from: note)

        if let learnedMatch = matchLearnedAlias(
            candidates: learnedAliasCandidates,
            aliases: learnedAliases,
            categories: categories
        ) {
            return TransactionParsingResult(
                type: learnedMatch.type,
                amount: amount,
                note: note,
                detectedCurrencyCode: detectedCurrencyCode,
                matchedCategory: learnedMatch.category,
                suggestedCategory: nil,
                learnedAliasCandidates: learnedAliasCandidates
            )
        }

        if let exactCategoryMatch = matchExistingCategoryName(
            candidates: learnedAliasCandidates,
            categories: categories
        ) {
            return TransactionParsingResult(
                type: categoryType(for: exactCategoryMatch),
                amount: amount,
                note: note,
                detectedCurrencyCode: detectedCurrencyCode,
                matchedCategory: exactCategoryMatch,
                suggestedCategory: nil,
                learnedAliasCandidates: learnedAliasCandidates
            )
        }

        if let commonMatch = matchCommonCategory(
            normalizedNote: normalizedNote,
            preferredType: type,
            categories: categories
        ) {
            return TransactionParsingResult(
                type: commonMatch.type,
                amount: amount,
                note: note,
                detectedCurrencyCode: detectedCurrencyCode,
                matchedCategory: commonMatch.existingCategory,
                suggestedCategory: commonMatch.suggestedCategory,
                learnedAliasCandidates: learnedAliasCandidates
            )
        }

        return TransactionParsingResult(
            type: type,
            amount: amount,
            note: note,
            detectedCurrencyCode: detectedCurrencyCode,
            matchedCategory: categories.first(where: { $0.name.normalizedAliasPhrase() == "other" }),
            suggestedCategory: nil,
            learnedAliasCandidates: learnedAliasCandidates
        )
    }

    private func matchLearnedAlias(
        candidates: [String],
        aliases: [CategoryAlias],
        categories: [Category]
    ) -> (type: TransactionType, category: Category)? {
        for candidate in candidates {
            guard let alias = aliases.first(where: { $0.phrase.normalizedAliasPhrase() == candidate }) else {
                continue
            }

            guard let category = categories.first(where: { $0.id == alias.categoryID }) else {
                continue
            }

            return (categoryType(for: category), category)
        }

        return nil
    }

    private func matchExistingCategoryName(
        candidates: [String],
        categories: [Category]
    ) -> Category? {
        for candidate in candidates {
            if let category = categories.first(where: { $0.name.normalizedAliasPhrase() == candidate }) {
                return category
            }
        }

        return nil
    }

    private func categoryType(for category: Category) -> TransactionType {
        let normalizedName = category.name.normalizedAliasPhrase()

        if let matchedSpec = parserCategorySpecs.first(where: { spec in
            spec.displayName.normalizedAliasPhrase() == normalizedName
                || spec.canonicalNames.contains(normalizedName)
                || spec.keywords.contains(normalizedName)
        }) {
            return matchedSpec.type
        }

        return .expense
    }

    private func matchCommonCategory(
        normalizedNote: String,
        preferredType: TransactionType,
        categories: [Category]
    ) -> (type: TransactionType, existingCategory: Category?, suggestedCategory: Category?)? {
        let tokens = Set(normalizedNote.split(separator: " ").map(String.init))
        var bestMatch: (spec: ParserCategorySpec, score: Int)?

        for spec in parserCategorySpecs {
            let score = spec.keywords.reduce(0) { partialResult, keyword in
                partialResult + (tokens.contains(keyword) || normalizedNote.contains(keyword) ? 1 : 0)
            }

            guard score > 0 else { continue }

            if let bestMatch {
                if bestMatch.score > score {
                    continue
                }

                if bestMatch.score == score, bestMatch.spec.type == preferredType {
                    continue
                }
            }

            bestMatch = (spec, score)
        }

        guard let bestMatch else { return nil }

        if let existingCategory = categories.first(where: { category in
            let normalizedName = category.name.normalizedAliasPhrase()
            return bestMatch.spec.canonicalNames.contains(normalizedName)
                || bestMatch.spec.keywords.contains(normalizedName)
        }) {
            return (bestMatch.spec.type, existingCategory, nil)
        }

        return (
            bestMatch.spec.type,
            nil,
            Category(
                name: bestMatch.spec.displayName,
                icon: bestMatch.spec.icon,
                colorHex: bestMatch.spec.colorHex
            )
        )
    }

    private func aliasCandidates(from note: String) -> [String] {
        let normalized = note.normalizedAliasPhrase()
        guard normalized.isEmpty == false else { return [] }

        var candidates: [String] = [normalized]
        let tokens = normalized.split(separator: " ").map(String.init)
        let stopwords = parserStopwords

        for token in tokens where token.count >= 3 && stopwords.contains(token) == false {
            candidates.append(token)
        }

        if tokens.count >= 2 {
            for index in 0..<(tokens.count - 1) {
                let phrase = "\(tokens[index]) \(tokens[index + 1])"
                candidates.append(phrase)
            }
        }

        return Array(NSOrderedSet(array: candidates)) as? [String] ?? candidates
    }

    private func matchCurrencyCode(from candidates: [String]) -> String? {
        for currencyAlias in parserCurrencyAliases {
            if candidates.contains(where: { currencyAlias.aliases.contains($0) }) {
                return currencyAlias.currencyCode
            }
        }

        return nil
    }

    private func removingCurrencyAliases(from note: String, currencyCode: String?) -> String {
        guard
            let currencyCode,
            let currencyAlias = parserCurrencyAliases.first(where: { $0.currencyCode == currencyCode })
        else {
            return note
        }

        let tokenPairs = note
            .split(whereSeparator: \.isWhitespace)
            .map { token -> (original: String, normalized: String) in
                let original = String(token)
                return (original: original, normalized: original.normalizedAliasPhrase())
            }
            .filter { $0.normalized.isEmpty == false }

        guard tokenPairs.isEmpty == false else { return note }

        let aliasTokenGroups = currencyAlias.aliases
            .map { $0.split(separator: " ").map(String.init) }
            .filter { $0.isEmpty == false }
            .sorted { $0.count > $1.count }

        var shouldRemove = Array(repeating: false, count: tokenPairs.count)
        var index = 0

        while index < tokenPairs.count {
            var matchedTokenCount: Int?

            for aliasTokens in aliasTokenGroups {
                guard index + aliasTokens.count <= tokenPairs.count else { continue }

                let candidateTokens = tokenPairs[index..<(index + aliasTokens.count)].map(\.normalized)
                if candidateTokens == aliasTokens {
                    matchedTokenCount = aliasTokens.count
                    break
                }
            }

            if let matchedTokenCount {
                for removalIndex in index..<(index + matchedTokenCount) {
                    shouldRemove[removalIndex] = true
                }
                index += matchedTokenCount
            } else {
                index += 1
            }
        }

        let cleanedTokens = zip(tokenPairs, shouldRemove)
            .compactMap { tokenPair, remove in
                remove ? nil : tokenPair.original
            }

        return cleanedTokens.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ParserCategorySpec {
    let type: TransactionType
    let displayName: String
    let icon: String
    let colorHex: String
    let canonicalNames: Set<String>
    let keywords: Set<String>
}

private let parserCategorySpecs: [ParserCategorySpec] = [
    ParserCategorySpec(
        type: .expense,
        displayName: "Food",
        icon: "fork.knife",
        colorHex: "#F4A261",
        canonicalNames: ["food", "groceries", "grocery"],
        keywords: [
            "coffee", "cafe", "latte", "breakfast", "lunch", "dinner", "restaurant", "meal", "groceries", "grocery", "snack", "burger", "pizza", "sushi", "starbucks", "food",
            "кофе", "кофейня", "еда", "продукты", "продукт", "ресторан", "кафе", "обед", "ужин", "завтрак", "перекус", "суши", "пицца", "бургер", "севен", "элевен", "seven eleven", "7 eleven", "7 11", "7eleven"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Transport",
        icon: "car.fill",
        colorHex: "#457B9D",
        canonicalNames: ["transport", "travel", "taxi"],
        keywords: [
            "taxi", "uber", "grab", "bolt", "metro", "subway", "bus", "train", "fuel", "gas", "petrol", "parking", "transport",
            "бензин", "топливо", "заправка", "азс", "проезд", "билет", "метро", "автобус", "такси", "электричка", "поезд", "транспорт", "парковка"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Shopping",
        icon: "bag.fill",
        colorHex: "#E76F51",
        canonicalNames: ["shopping", "clothes", "clothing"],
        keywords: ["shopping", "clothes", "shirt", "shoes", "dress", "mall", "store", "amazon", "uniqlo", "zara"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Housing",
        icon: "house.fill",
        colorHex: "#6D597A",
        canonicalNames: ["housing", "rent", "mortgage"],
        keywords: ["rent", "mortgage", "apartment", "condo", "housing"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Utilities",
        icon: "bolt.fill",
        colorHex: "#FFBE0B",
        canonicalNames: ["utilities", "bills"],
        keywords: ["electric", "electricity", "water", "internet", "wifi", "phone", "mobile", "utility", "utilities", "bill", "subscription", "netflix", "spotify"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Health",
        icon: "cross.case.fill",
        colorHex: "#E63946",
        canonicalNames: ["health", "medical"],
        keywords: ["doctor", "pharmacy", "medicine", "medical", "hospital", "dentist", "health"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Entertainment",
        icon: "gamecontroller.fill",
        colorHex: "#3A86FF",
        canonicalNames: ["entertainment", "fun"],
        keywords: ["movie", "cinema", "concert", "game", "games", "bar", "beer", "wine", "party", "entertainment"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Education",
        icon: "graduationcap.fill",
        colorHex: "#06D6A0",
        canonicalNames: ["education", "study"],
        keywords: ["course", "tuition", "school", "education", "book", "books", "class", "study"]
    ),
    ParserCategorySpec(
        type: .income,
        displayName: "Salary",
        icon: "banknote.fill",
        colorHex: "#2A9D8F",
        canonicalNames: ["salary", "paycheck", "income"],
        keywords: ["salary", "payroll", "paycheck", "wage", "bonus", "income", "зарплата", "получка", "зп", "аванс", "оклад", "премия", "доход"]
    ),
    ParserCategorySpec(
        type: .income,
        displayName: "Freelance",
        icon: "briefcase.fill",
        colorHex: "#06D6A0",
        canonicalNames: ["freelance", "work"],
        keywords: ["freelance", "client", "project", "invoice", "gig", "contract"]
    ),
    ParserCategorySpec(
        type: .income,
        displayName: "Gift",
        icon: "gift.fill",
        colorHex: "#F4A261",
        canonicalNames: ["gift", "present"],
        keywords: ["gift", "present", "refund", "cashback", "rebate"]
    )
]

private let parserStopwords: Set<String> = [
    "the", "and", "for", "with", "from", "this", "that", "мой", "мои", "моя", "мое", "на", "в", "с", "за", "от", "до", "по", "и", "ของ", "ค่า", "กับ", "จาก", "ไป"
]

private struct ParserCurrencyAlias {
    let currencyCode: String
    let aliases: Set<String>
}

private let parserCurrencyAliases: [ParserCurrencyAlias] = parserSupportedCurrencyCodes.map { currencyCode in
    ParserCurrencyAlias(
        currencyCode: currencyCode,
        aliases: makeCurrencyAliases(
            currencyCode: currencyCode,
            extras: parserCurrencyExtraAliases[currencyCode] ?? []
        )
    )
}

private let parserSupportedCurrencyCodes: [String] = [
    "USD", "EUR", "GBP", "JPY", "CNY", "THB", "RUB", "VND", "USDT", "AUD",
    "CAD", "CHF", "SGD", "HKD", "NZD", "AED", "SAR", "QAR", "KWD", "BHD",
    "OMR", "JOD", "ILS", "TRY", "INR", "KRW", "TWD", "MYR", "IDR", "PHP",
    "PKR", "BDT", "LKR", "NPR", "KZT", "UZS", "GEL", "AMD", "AZN", "UAH",
    "PLN", "CZK", "HUF", "RON", "BGN", "RSD", "HRK", "DKK", "NOK", "SEK",
    "ZAR", "EGP", "MAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "NGN"
]

private let parserCurrencyExtraAliases: [String: [String]] = [
    "USD": ["dollar", "dollars", "us dollar", "us dollars", "buck", "bucks", "greenback", "доллар", "доллары", "бакс", "баксы", "дол"],
    "EUR": ["euro", "euros", "евро"],
    "GBP": ["pound", "pounds", "british pound", "sterling", "фунт", "фунты", "британский фунт"],
    "JPY": ["yen", "japanese yen", "иена", "йена", "иены"],
    "CNY": ["yuan", "yuan", "renminbi", "chinese yuan", "юань", "китайский юань"],
    "THB": ["baht", "thai baht", "бат", "баты", "батов", "тайский бат"],
    "RUB": ["ruble", "rubles", "rouble", "roubles", "рубль", "рубли", "руб", "р"],
    "VND": ["dong", "dongs", "viet nam dong", "vietnam dong", "донг", "донги", "вьетнамский донг"],
    "USDT": ["tether", "tether usd", "tether usdt", "usd tether", "тезер", "тетер", "юсдт"],
    "AUD": ["australian dollar", "aussie dollar", "австралийский доллар"],
    "CAD": ["canadian dollar", "loonie", "канадский доллар"],
    "CHF": ["swiss franc", "franc", "francs", "швейцарский франк", "франк", "франки"],
    "SGD": ["singapore dollar", "сингапурский доллар"],
    "HKD": ["hong kong dollar", "гонконгский доллар"],
    "NZD": ["new zealand dollar", "киви", "новозеландский доллар"],
    "AED": ["dirham", "uae dirham", "дирхам", "дирхамы"],
    "SAR": ["saudi riyal", "riyal", "саудовский риял", "риял"],
    "QAR": ["qatari riyal", "катарский риял"],
    "KWD": ["kuwaiti dinar", "кувейтский динар"],
    "BHD": ["bahraini dinar", "бахрейнский динар"],
    "OMR": ["omani rial", "оманский риал"],
    "JOD": ["jordanian dinar", "иорданский динар"],
    "ILS": ["shekel", "new shekel", "израильский шекель", "шекель"],
    "TRY": ["turkish lira", "lira", "лира", "турецкая лира"],
    "INR": ["indian rupee", "rupee", "рупия", "индийская рупия"],
    "KRW": ["won", "korean won", "вона", "корейская вона"],
    "TWD": ["new taiwan dollar", "taiwan dollar", "тайваньский доллар"],
    "MYR": ["malaysian ringgit", "ringgit", "ринггит", "малайзийский ринггит"],
    "IDR": ["indonesian rupiah", "rupiah", "рупия", "индонезийская рупия"],
    "PHP": ["philippine peso", "peso", "филиппинский песо", "песо"],
    "PKR": ["pakistani rupee", "пакистанская рупия"],
    "BDT": ["taka", "bangladeshi taka", "така", "бангладешская така"],
    "LKR": ["sri lankan rupee", "шри ланкийская рупия"],
    "NPR": ["nepalese rupee", "непальская рупия"],
    "KZT": ["tenge", "тенге", "казахстанский тенге"],
    "UZS": ["uzbekistani som", "uzbek som", "сум", "узбекский сум"],
    "GEL": ["lari", "лари", "грузинский лари"],
    "AMD": ["dram", "dram", "армянский драм", "драм"],
    "AZN": ["manat", "манат", "азербайджанский манат"],
    "UAH": ["hryvnia", "гривна", "гривны", "украинская гривна"],
    "PLN": ["zloty", "zl", "злотый", "злотых", "польский злотый"],
    "CZK": ["czech koruna", "koruna", "крона", "чешская крона"],
    "HUF": ["forint", "форинт", "венгерский форинт"],
    "RON": ["romanian leu", "leu", "лей", "румынский лей"],
    "BGN": ["lev", "лев", "болгарский лев"],
    "RSD": ["serbian dinar", "сербский динар"],
    "HRK": ["croatian kuna", "kuna", "куна", "хорватская куна"],
    "DKK": ["danish krone", "датская крона"],
    "NOK": ["norwegian krone", "норвежская крона"],
    "SEK": ["swedish krona", "шведская крона"],
    "ZAR": ["rand", "рэнд", "южноафриканский рэнд"],
    "EGP": ["egyptian pound", "египетский фунт"],
    "MAD": ["moroccan dirham", "марокканский дирхам"],
    "MXN": ["mexican peso", "мексиканский песо"],
    "BRL": ["brazilian real", "real", "реал", "бразильский реал"],
    "ARS": ["argentine peso", "аргентинский песо"],
    "CLP": ["chilean peso", "чилийский песо"],
    "COP": ["colombian peso", "колумбийский песо"],
    "PEN": ["peruvian sol", "sol", "перуанский соль"],
    "NGN": ["naira", "найра", "нигерийская найра"]
]

private func makeCurrencyAliases(currencyCode: String, extras: [String]) -> Set<String> {
    var aliases = Set<String>()
    let locales = ["en_US", "ru_RU", "th_TH"]

    aliases.insert(currencyCode)

    for localeIdentifier in locales {
        let locale = Locale(identifier: localeIdentifier)
        if let localizedName = locale.localizedString(forCurrencyCode: currencyCode) {
            aliases.insert(localizedName)
        }
    }

    for extra in extras {
        aliases.insert(extra)
    }

    return Set(
        aliases
            .map { $0.normalizedAliasPhrase() }
            .filter { $0.isEmpty == false }
    )
}
