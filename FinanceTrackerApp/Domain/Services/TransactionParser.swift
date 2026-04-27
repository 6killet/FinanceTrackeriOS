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

        let normalizedNote = note.normalizedAliasPhrase()
        let learnedAliasCandidates = aliasCandidates(from: note)
        let detectedCurrencyCode = matchCurrencyCode(from: learnedAliasCandidates)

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

private let parserCurrencyAliases: [ParserCurrencyAlias] = [
    ParserCurrencyAlias(
        currencyCode: "USD",
        aliases: ["usd", "dollar", "dollars", "buck", "bucks", "доллар", "доллары", "бакс", "баксы"]
    ),
    ParserCurrencyAlias(
        currencyCode: "THB",
        aliases: ["thb", "baht", "thai baht", "бат", "баты", "батов", "тайский бат"]
    ),
    ParserCurrencyAlias(
        currencyCode: "RUB",
        aliases: ["rub", "ruble", "rubles", "рубль", "рубли", "руб", "р"]
    ),
    ParserCurrencyAlias(
        currencyCode: "VND",
        aliases: ["vnd", "dong", "dongs", "донг", "донги", "вьетнамский донг"]
    )
]
