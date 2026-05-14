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
        guard let amount = Decimal(string: String(amountString)), amount > 0, amount <= Transaction.maxAmount else {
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
        guard normalizedNote.isEmpty == false else { return nil }

        let matchedSpec: ParserCategorySpec?
        if let bestAlias = bestAliasMatch(for: normalizedNote) {
            matchedSpec = parserCategorySpecs.first(where: { $0.categoryKey == bestAlias.categoryId })
        } else {
            matchedSpec = legacyCategorySpecMatch(for: normalizedNote)
        }

        guard let bestMatch = matchedSpec else {
            return nil
        }

        if let existingCategory = categories.first(where: { category in
            let normalizedName = category.name.normalizedAliasPhrase()
            return bestMatch.canonicalNames.contains(normalizedName)
                || bestMatch.keywords.contains(normalizedName)
        }) {
            return (bestMatch.type, existingCategory, nil)
        }

        return (
            bestMatch.type,
            nil,
            Category(
                name: bestMatch.displayName,
                icon: bestMatch.icon,
                colorHex: bestMatch.colorHex
            )
        )
    }

    private func bestAliasMatch(for normalizedNote: String) -> AliasEntry? {
        let tokens = normalizedNote.split(separator: " ").map(String.init)
        let tokenSet = Set(tokens)
        let entries = parserAliasEntries

        let exactMatches = entries.enumerated().compactMap { index, entry -> AliasCandidate? in
            guard normalizedNote.containsNormalizedPhrase(entry.normalizedText) else { return nil }
            return AliasCandidate(entry: entry, index: index, distance: 0)
        }

        if let bestExact = bestAliasCandidate(exactMatches, typo: false) {
            return bestExact.entry
        }

        let keywordMatches = entries.enumerated().compactMap { index, entry -> AliasCandidate? in
            guard entry.normalizedTokens.count == 1 else { return nil }
            guard shouldAllowKeywordAlias(entry.normalizedText) else { return nil }
            guard tokenSet.contains(entry.normalizedText) else { return nil }
            return AliasCandidate(entry: entry, index: index, distance: 0)
        }

        if let bestKeyword = bestAliasCandidate(keywordMatches, typo: false) {
            return bestKeyword.entry
        }

        let typoMatches = entries.enumerated().compactMap { index, entry -> AliasCandidate? in
            guard entry.normalizedTokens.count == 1 else { return nil }
            let alias = entry.normalizedText
            guard shouldAllowTypoAlias(alias) else { return nil }

            var bestDistance: Int?
            for token in tokens {
                guard shouldAllowTypoToken(token) else { continue }
                let maxDistance = maxTypoDistance(for: alias)
                let distance = levenshteinDistance(token, alias, maximum: maxDistance)
                guard distance <= maxDistance else { continue }
                if bestDistance == nil || distance < bestDistance! {
                    bestDistance = distance
                }
            }

            guard let bestDistance else { return nil }
            return AliasCandidate(entry: entry, index: index, distance: bestDistance)
        }

        return bestAliasCandidate(typoMatches, typo: true)?.entry
    }

    private func legacyCategorySpecMatch(for normalizedNote: String) -> ParserCategorySpec? {
        let candidates = parserCategorySpecs.enumerated().compactMap { specIndex, spec -> (spec: ParserCategorySpec, length: Int, index: Int)? in
            let phrases = spec.canonicalNames.union(spec.keywords)
            guard let bestPhrase = phrases
                .filter({ normalizedNote.containsNormalizedPhrase($0) })
                .max(by: { $0.count < $1.count })
            else {
                return nil
            }

            return (spec, bestPhrase.count, specIndex)
        }

        return candidates.sorted { lhs, rhs in
            if lhs.length != rhs.length {
                return lhs.length > rhs.length
            }

            return lhs.index < rhs.index
        }
        .first?
        .spec
    }

    private func bestAliasCandidate(_ candidates: [AliasCandidate], typo: Bool) -> AliasCandidate? {
        candidates.sorted { lhs, rhs in
            if typo, lhs.distance != rhs.distance {
                return lhs.distance < rhs.distance
            }

            if lhs.entry.priority != rhs.entry.priority {
                return lhs.entry.priority > rhs.entry.priority
            }

            if lhs.entry.normalizedText.count != rhs.entry.normalizedText.count {
                return lhs.entry.normalizedText.count > rhs.entry.normalizedText.count
            }

            return lhs.index < rhs.index
        }
        .first
    }

    private func shouldAllowKeywordAlias(_ alias: String) -> Bool {
        alias.count >= 3 || parserShortKeywordWhitelist.contains(alias)
    }

    private func shouldAllowTypoAlias(_ alias: String) -> Bool {
        alias.count >= 5
            && alias.containsOnlyLetters
            && parserCurrencyCodeTokens.contains(alias) == false
    }

    private func shouldAllowTypoToken(_ token: String) -> Bool {
        token.count >= 5
            && token.containsOnlyLetters
            && parserCurrencyCodeTokens.contains(token) == false
    }

    private func maxTypoDistance(for token: String) -> Int {
        token.count >= 8 ? 2 : 1
    }

    private func levenshteinDistance(_ lhs: String, _ rhs: String, maximum: Int) -> Int {
        let lhs = Array(lhs)
        let rhs = Array(rhs)

        if abs(lhs.count - rhs.count) > maximum {
            return maximum + 1
        }

        var previous = Array(0...rhs.count)
        var current = Array(repeating: 0, count: rhs.count + 1)

        for lhsIndex in 1...lhs.count {
            current[0] = lhsIndex
            var rowMinimum = current[0]

            for rhsIndex in 1...rhs.count {
                let substitutionCost = lhs[lhsIndex - 1] == rhs[rhsIndex - 1] ? 0 : 1
                current[rhsIndex] = min(
                    previous[rhsIndex] + 1,
                    current[rhsIndex - 1] + 1,
                    previous[rhsIndex - 1] + substitutionCost
                )
                rowMinimum = min(rowMinimum, current[rhsIndex])
            }

            if rowMinimum > maximum {
                return maximum + 1
            }

            swap(&previous, &current)
        }

        return previous[rhs.count]
    }

    private func aliasCandidates(from note: String) -> [String] {
        let normalized = note.normalizedAliasPhrase()
        guard normalized.isEmpty == false else { return [] }

        var candidates: [String] = []
        appendAliasCandidate(normalized, to: &candidates)
        let tokens = normalized.split(separator: " ").map(String.init)
        let stopwords = parserStopwords

        for token in tokens where shouldKeepAliasCandidate(token, stopwords: stopwords) {
            appendAliasCandidate(token, to: &candidates)
        }

        if tokens.count >= 2 {
            for index in 0..<(tokens.count - 1) {
                let phrase = "\(tokens[index]) \(tokens[index + 1])"
                appendAliasCandidate(phrase, to: &candidates)
            }
        }

        return Array(NSOrderedSet(array: candidates)) as? [String] ?? candidates
    }

    private func appendAliasCandidate(_ candidate: String, to candidates: inout [String]) {
        guard candidate.count <= CategoryAlias.maxPhraseLength else { return }
        candidates.append(candidate)
    }

    private func shouldKeepAliasCandidate(_ token: String, stopwords: Set<String>) -> Bool {
        guard stopwords.contains(token) == false else { return false }
        guard token.isEmpty == false else { return false }

        if token.count >= 3 {
            return true
        }

        // Keep short non-Latin tokens like 円 / 원 / 元 so localized currency aliases survive parsing.
        return token.unicodeScalars.contains { $0.isASCII == false }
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

private enum AliasMatchType {
    case exactPhrase
    case keyword
    case brand
    case slang
    case typoVariant
}

private struct AliasEntry {
    let text: String
    let categoryId: String
    let language: String
    let priority: Int
    let matchType: AliasMatchType

    var normalizedText: String {
        text.normalizedAliasPhrase()
    }

    var normalizedTokens: [String] {
        normalizedText.split(separator: " ").map(String.init)
    }
}

private struct AliasCandidate {
    let entry: AliasEntry
    let index: Int
    let distance: Int
}

private struct ParserCategorySpec {
    let type: TransactionType
    let displayName: String
    let icon: String
    let colorHex: String
    let canonicalNames: Set<String>
    let keywords: Set<String>

    var categoryKey: String {
        displayName.normalizedAliasPhrase()
    }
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
            "кофе", "кофейня", "еда", "продукты", "продукт", "ресторан", "кафе", "обед", "ужин", "завтрак", "перекус", "суши", "пицца", "бургер", "севен", "элевен", "seven eleven", "7 eleven", "7 11", "7eleven",
            "comida", "restaurante", "desayuno", "almuerzo", "cena", "mercado", "supermercado", "abarrotes", "cafe",
            "nourriture", "restaurant", "petit dejeuner", "dejeuner", "diner", "courses", "supermarche",
            "essen", "restaurant", "fruhstuck", "mittagessen", "abendessen", "lebensmittel", "supermarkt",
            "comida", "restaurante", "pequeno almoco", "almoco", "jantar", "mercearia", "supermercado",
            "食費", "食事", "ご飯", "朝食", "昼食", "夕食", "レストラン", "カフェ", "コーヒー", "スーパー",
            "식비", "식사", "아침", "점심", "저녁", "레스토랑", "카페", "마트",
            "吃饭", "餐饮", "早餐", "午餐", "晚餐", "咖啡", "饭", "超市", "餐厅"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Groceries",
        icon: "cart.fill",
        colorHex: "#2A9D8F",
        canonicalNames: ["groceries", "grocery", "supermarket"],
        keywords: ["groceries", "grocery", "supermarket", "market", "mart", "продукты", "супермаркет", "магазин"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Delivery",
        icon: "takeoutbag.and.cup.and.straw.fill",
        colorHex: "#F77F00",
        canonicalNames: ["delivery", "food delivery"],
        keywords: ["delivery", "доставка", "доставка еды", "grabfood", "foodpanda", "яндекс еда"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Transport",
        icon: "car.fill",
        colorHex: "#457B9D",
        canonicalNames: ["transport", "travel", "taxi"],
        keywords: [
            "taxi", "uber", "grab", "bolt", "metro", "subway", "bus", "train", "fuel", "gas", "petrol", "parking", "transport",
            "бензин", "топливо", "заправка", "азс", "проезд", "билет", "метро", "автобус", "такси", "электричка", "поезд", "транспорт", "парковка",
            "transporte", "taxi", "uber", "gasolina", "metro", "autobus", "tren", "parking", "aparcamiento",
            "transport", "taxi", "essence", "metro", "bus", "train", "parking",
            "transport", "taxi", "benzin", "u bahn", "bahn", "zug", "bus", "parken",
            "transporte", "taxi", "gasolina", "metro", "comboio", "trem", "autocarro", "onibus", "estacionamento",
            "交通", "タクシー", "電車", "地下鉄", "バス", "ガソリン", "駐車場",
            "교통", "택시", "지하철", "버스", "기차", "주유", "주차",
            "交通", "打车", "出租车", "地铁", "公交", "火车", "高铁", "加油", "停车"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Travel",
        icon: "airplane",
        colorHex: "#118AB2",
        canonicalNames: ["travel", "trip", "hotel"],
        keywords: ["travel", "trip", "hotel", "booking", "airbnb", "поездка", "путешествие", "отель"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Shopping",
        icon: "bag.fill",
        colorHex: "#E76F51",
        canonicalNames: ["shopping", "clothes", "clothing"],
        keywords: [
            "shopping", "clothes", "shirt", "shoes", "dress", "mall", "store", "amazon", "uniqlo", "zara",
            "compras", "ropa", "camisa", "zapatos", "tienda",
            "shopping", "vetements", "chaussures", "magasin",
            "shopping", "kleidung", "schuhe", "laden",
            "compras", "roupa", "sapatos", "loja",
            "買い物", "服", "靴", "店",
            "쇼핑", "옷", "신발", "가게",
            "购物", "衣服", "鞋", "商店"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Subscriptions",
        icon: "repeat.circle.fill",
        colorHex: "#8338EC",
        canonicalNames: ["subscriptions", "subscription", "sub"],
        keywords: ["subscription", "subscriptions", "netflix", "spotify", "подписка", "подписки", "спотифай"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Home",
        icon: "house.fill",
        colorHex: "#6D597A",
        canonicalNames: ["home", "housing", "rent", "mortgage", "utilities"],
        keywords: [
            "rent", "mortgage", "apartment", "condo", "housing",
            "alquiler", "hipoteca", "apartamento", "vivienda",
            "loyer", "hypotheque", "appartement", "logement",
            "miete", "hypothek", "wohnung", "wohnen",
            "renda", "aluguel", "hipoteca", "apartamento", "habitacao",
            "家賃", "住宅", "住居", "マンション",
            "월세", "전세", "주거", "집세",
            "房租", "住房", "房贷", "公寓"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Utilities",
        icon: "bolt.fill",
        colorHex: "#FFBE0B",
        canonicalNames: ["utilities", "bills"],
        keywords: [
            "electric", "electricity", "water", "internet", "wifi", "phone", "mobile", "utility", "utilities", "bill", "subscription", "netflix", "spotify",
            "luz", "agua", "internet", "wifi", "telefono", "movil", "factura", "suscripcion",
            "electricite", "eau", "internet", "wifi", "telephone", "facture", "abonnement",
            "strom", "wasser", "internet", "wifi", "handy", "rechnung", "abo",
            "luz", "agua", "internet", "wifi", "telemovel", "celular", "conta", "subscricao", "assinatura",
            "電気", "水道", "ネット", "インターネット", "携帯", "電話", "請求", "サブスク",
            "전기", "수도", "인터넷", "와이파이", "휴대폰", "전화", "요금", "구독",
            "电费", "水费", "网费", "网络", "手机", "电话费", "账单", "订阅"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Health",
        icon: "cross.case.fill",
        colorHex: "#E63946",
        canonicalNames: ["health", "medical"],
        keywords: [
            "doctor", "pharmacy", "medicine", "medical", "hospital", "dentist", "health",
            "doctor", "medico", "farmacia", "medicina", "hospital", "dentista", "salud",
            "medecin", "pharmacie", "medicament", "hopital", "dentiste", "sante",
            "arzt", "apotheke", "medizin", "krankenhaus", "zahnarzt", "gesundheit",
            "medico", "farmacia", "medicina", "hospital", "dentista", "saude",
            "病院", "薬", "薬局", "医者", "歯医者", "健康",
            "병원", "약", "약국", "의사", "치과", "건강",
            "医院", "药", "药店", "医生", "牙医", "健康"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Fitness",
        icon: "figure.strengthtraining.traditional",
        colorHex: "#06D6A0",
        canonicalNames: ["fitness", "gym", "sport"],
        keywords: ["fitness", "gym", "workout", "training", "зал", "спортзал", "качалка", "тренировка"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Beauty",
        icon: "scissors",
        colorHex: "#F72585",
        canonicalNames: ["beauty", "haircut", "salon"],
        keywords: ["beauty", "haircut", "barber", "salon", "стрижка", "барбер", "салон", "маникюр"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Entertainment",
        icon: "gamecontroller.fill",
        colorHex: "#3A86FF",
        canonicalNames: ["entertainment", "fun"],
        keywords: [
            "movie", "cinema", "concert", "game", "games", "bar", "beer", "wine", "party", "entertainment",
            "cine", "pelicula", "concierto", "juego", "bar", "cerveza", "fiesta", "entretenimiento",
            "cinema", "film", "concert", "jeu", "bar", "biere", "soiree", "divertissement",
            "kino", "film", "konzert", "spiel", "bar", "bier", "party", "unterhaltung",
            "cinema", "filme", "concerto", "jogo", "bar", "cerveja", "festa", "entretenimento",
            "映画", "ライブ", "ゲーム", "バー", "ビール", "娯楽",
            "영화", "콘서트", "게임", "술", "맥주", "오락",
            "电影", "演唱会", "游戏", "酒吧", "啤酒", "娱乐"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Gifts",
        icon: "gift.fill",
        colorHex: "#F4A261",
        canonicalNames: ["gifts", "gift", "present", "donation"],
        keywords: ["gift", "gifts", "present", "donation", "подарок", "подарки", "донат"]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Education",
        icon: "graduationcap.fill",
        colorHex: "#06D6A0",
        canonicalNames: ["education", "study"],
        keywords: [
            "course", "tuition", "school", "education", "book", "books", "class", "study",
            "curso", "colegiatura", "escuela", "educacion", "libro", "clase", "estudio",
            "cours", "ecole", "education", "livre", "classe", "etude",
            "kurs", "schule", "bildung", "buch", "klasse", "studium",
            "curso", "escola", "educacao", "livro", "aula", "estudo",
            "授業", "学校", "教育", "本", "勉強", "講座",
            "수업", "학교", "교육", "책", "공부", "강의",
            "课程", "学费", "学校", "教育", "书", "学习", "上课"
        ]
    ),
    ParserCategorySpec(
        type: .income,
        displayName: "Income",
        icon: "banknote.fill",
        colorHex: "#2A9D8F",
        canonicalNames: ["salary", "paycheck", "income"],
        keywords: [
            "salary", "payroll", "paycheck", "wage", "bonus", "income", "зарплата", "получка", "зп", "аванс", "оклад", "премия", "доход",
            "salario", "nomina", "ingreso", "sueldo", "paga",
            "salaire", "paie", "revenu", "prime",
            "gehalt", "lohn", "einkommen", "bonus",
            "salario", "ordenado", "rendimento", "receita", "bonus",
            "給料", "給与", "収入", "ボーナス",
            "월급", "급여", "수입", "보너스",
            "工资", "薪水", "收入", "奖金"
        ]
    ),
    ParserCategorySpec(
        type: .income,
        displayName: "Freelance",
        icon: "briefcase.fill",
        colorHex: "#06D6A0",
        canonicalNames: ["freelance", "work"],
        keywords: [
            "freelance", "client", "project", "invoice", "gig", "contract",
            "freelance", "cliente", "proyecto", "factura", "contrato",
            "freelance", "client", "projet", "facture", "contrat",
            "freelance", "kunde", "projekt", "rechnung", "vertrag",
            "freelance", "cliente", "projeto", "fatura", "contrato",
            "フリーランス", "案件", "請求", "契約", "クライアント",
            "프리랜서", "클라이언트", "프로젝트", "청구서", "계약",
            "自由职业", "客户", "项目", "发票", "合同"
        ]
    ),
    ParserCategorySpec(
        type: .expense,
        displayName: "Other",
        icon: "tag",
        colorHex: "#6D597A",
        canonicalNames: ["other", "misc", "unknown"],
        keywords: ["other", "misc", "unknown", "другое", "прочее", "разное"]
    )
]

private let parserShortKeywordWhitelist: Set<String> = ["ps", "wb", "kfc", "711", "7/11", "кб", "зп"]
private let parserCurrencyCodeTokens = Set(parserSupportedCurrencyCodes.map { $0.lowercased().normalizedAliasPhrase() })

private let parserAliasEntries: [AliasEntry] = makeParserAliasEntries()

private func makeParserAliasEntries() -> [AliasEntry] {
    var entries: [AliasEntry] = []

    func add(
        _ texts: [String],
        categoryId: String,
        language: String,
        priority: Int,
        matchType: AliasMatchType
    ) {
        for text in texts {
            entries.append(
                AliasEntry(
                    text: text,
                    categoryId: categoryId,
                    language: language,
                    priority: priority,
                    matchType: matchType
                )
            )
        }
    }

    add(["яндекс еда", "grab food", "grabfood", "foodpanda", "line man", "lineman"], categoryId: "delivery", language: "any", priority: 100, matchType: .brand)
    add(["grab bike", "grab car", "bolt bike", "bolt car", "яндекс такси"], categoryId: "transport", language: "any", priority: 95, matchType: .brand)
    add(["7/11", "711", "7 eleven", "big c", "lotus", "makro", "пятерочка", "магнит", "лента", "ашан", "перекресток"], categoryId: "groceries", language: "any", priority: 90, matchType: .brand)
    add(["grab", "bolt"], categoryId: "transport", language: "any", priority: 60, matchType: .brand)
    add(["самокат"], categoryId: "delivery", language: "ru", priority: 60, matchType: .brand)
    add(["market"], categoryId: "groceries", language: "en", priority: 50, matchType: .keyword)
    add(["самокат доставка"], categoryId: "delivery", language: "ru", priority: 100, matchType: .exactPhrase)
    add(["самокат поездка"], categoryId: "transport", language: "ru", priority: 95, matchType: .exactPhrase)

    add(["кофе", "коф", "капуч", "капучино", "латте", "латэ", "американо", "раф", "чай", "поесть", "еда", "обед", "ужин", "завтрак", "перекус", "кафе", "ресторан", "рестик", "столовая", "фудкорт", "фуд корт", "бургер", "шавуха", "шаурма", "суши", "роллы", "пицца", "мак", "вкусно и точка", "кфс", "ростикс", "додо", "теремок"], categoryId: "food", language: "ru", priority: 70, matchType: .keyword)
    add(["продукты", "продуктовый", "магаз", "магазин", "супермаркет", "рынок", "пятерка", "пятерочка", "магнит", "лента", "ашан", "перек", "перекресток", "вб", "wb", "wildberries", "озон", "ozon", "fixprice", "фикс", "кб", "красное белое", "лавка", "яндекс лавка"], categoryId: "groceries", language: "ru", priority: 75, matchType: .keyword)
    add(["такси", "яндекс такси", "uber", "убер", "bolt", "болт", "grab", "метро", "автобус", "маршрутка", "элка", "электричка", "поезд", "билет", "аэропорт", "самолет", "бенз", "бензин", "топливо", "заправка", "каршер", "каршеринг", "самокат поездка"], categoryId: "transport", language: "ru", priority: 75, matchType: .keyword)
    add(["доставка", "доставка еды", "яндекс еда", "yandex food", "деливери", "delivery club", "самокат доставка", "еда доставка"], categoryId: "delivery", language: "ru", priority: 80, matchType: .keyword)
    add(["одежда", "обувь", "шопинг", "покупки", "купил", "купила", "вещи", "кроссы", "кроссовки", "футболка", "джинсы", "куртка", "zara", "h&m", "hm", "uniqlo", "nike", "adidas", "puma", "asos"], categoryId: "shopping", language: "ru", priority: 70, matchType: .keyword)
    add(["подписка", "подписки", "спотифай", "spotify", "нетфликс", "netflix", "ютуб", "youtube", "youtube premium", "icloud", "chatgpt", "openai", "tg premium", "телега прем", "telegram premium", "notion", "figma", "canva", "adobe"], categoryId: "subscriptions", language: "ru", priority: 80, matchType: .brand)
    add(["бар", "клуб", "кино", "фильм", "игры", "игра", "steam", "стим", "playstation", "ps", "xbox", "туса", "тусовка", "вечеринка", "кальян", "концерт", "караоке"], categoryId: "entertainment", language: "ru", priority: 70, matchType: .keyword)
    add(["аптека", "таблетки", "лекарства", "врач", "доктор", "больница", "клиника", "стоматолог", "зубы", "анализы", "медицина"], categoryId: "health", language: "ru", priority: 70, matchType: .keyword)
    add(["зал", "спортзал", "качалка", "треня", "тренировка", "спорт", "йога", "бокс", "муай тай", "абонемент", "протеин"], categoryId: "fitness", language: "ru", priority: 70, matchType: .keyword)
    add(["аренда", "квартира", "дом", "коммуналка", "инет", "интернет", "вайфай", "wifi", "свет", "электричество", "вода", "уборка", "стирка", "прачка"], categoryId: "home", language: "ru", priority: 70, matchType: .keyword)
    add(["курс", "курсы", "книга", "книги", "обучение", "урок", "занятие", "школа", "универ", "университет", "английский"], categoryId: "education", language: "ru", priority: 70, matchType: .keyword)
    add(["поездка", "путешествие", "отель", "хостел", "виза", "тур", "отпуск", "билеты", "airbnb", "booking", "agoda"], categoryId: "travel", language: "ru", priority: 70, matchType: .keyword)
    add(["стрижка", "барбер", "салон", "ногти", "маникюр", "массаж", "спа", "spa", "косметика", "уход", "крем", "шампунь"], categoryId: "beauty", language: "ru", priority: 70, matchType: .keyword)
    add(["подарок", "подарки", "донат", "пожертвование", "благотворительность", "день рождения", "др"], categoryId: "gifts", language: "ru", priority: 70, matchType: .keyword)
    add(["доход", "зарплата", "зп", "аванс", "премия", "бонус", "кэшбек", "кешбек", "возврат", "фриланс", "оплата", "получил", "пришло", "перевод", "гонорар"], categoryId: "income", language: "ru", priority: 80, matchType: .keyword)
    add(["другое", "прочее", "разное", "хз", "не знаю", "что-то"], categoryId: "other", language: "ru", priority: 40, matchType: .keyword)

    add(["coffee", "latte", "cappuccino", "americano", "tea", "food", "meal", "lunch", "dinner", "breakfast", "snack", "cafe", "restaurant", "pizza", "burger", "sushi", "ramen", "kebab", "starbucks", "mcdonalds", "mcdonald's", "mcd", "kfc", "subway"], categoryId: "food", language: "en", priority: 70, matchType: .keyword)
    add(["groceries", "grocery", "supermarket", "market", "mart", "711", "7/11", "7 eleven", "bigc", "big c", "lotus", "lotus's", "makro", "tops", "villa market", "family mart", "lawson"], categoryId: "groceries", language: "en", priority: 75, matchType: .keyword)
    add(["transport", "taxi", "cab", "ride", "bike", "motorbike", "bus", "train", "metro", "bts", "mrt", "airport", "flight", "plane", "grab", "grab bike", "grab car", "bolt", "bolt bike", "bolt car", "uber", "fuel", "gas", "petrol", "shell", "ptt", "bangchak", "caltex"], categoryId: "transport", language: "en", priority: 75, matchType: .keyword)
    add(["delivery", "food delivery", "grabfood", "grab food", "foodpanda", "line man", "lineman", "robinhood"], categoryId: "delivery", language: "en", priority: 80, matchType: .keyword)
    add(["shopping", "shop", "buy", "purchase", "mall", "clothes", "clothing", "shoes", "sneakers", "uniqlo", "zara", "h&m", "hm", "nike", "adidas", "puma", "lazada", "shopee", "amazon"], categoryId: "shopping", language: "en", priority: 70, matchType: .keyword)
    add(["subscription", "subscriptions", "sub", "monthly", "plan", "spotify", "netflix", "youtube premium", "icloud", "chatgpt", "openai", "notion", "figma", "canva", "adobe", "telegram premium"], categoryId: "subscriptions", language: "en", priority: 80, matchType: .brand)
    add(["entertainment", "fun", "cinema", "movie", "movies", "game", "games", "gaming", "club", "bar", "party", "concert", "karaoke", "steam", "playstation", "ps", "xbox", "app store"], categoryId: "entertainment", language: "en", priority: 70, matchType: .keyword)
    add(["health", "doctor", "hospital", "clinic", "pharmacy", "medicine", "dentist", "therapy", "medical", "boots", "watsons"], categoryId: "health", language: "en", priority: 70, matchType: .keyword)
    add(["fitness", "gym", "sport", "workout", "training", "yoga", "boxing", "muay thai", "protein"], categoryId: "fitness", language: "en", priority: 70, matchType: .keyword)
    add(["home", "house", "rent", "apartment", "condo", "room", "utilities", "electricity", "water", "internet", "wifi", "cleaning", "laundry"], categoryId: "home", language: "en", priority: 70, matchType: .keyword)
    add(["education", "course", "courses", "book", "books", "learning", "school", "university", "lesson", "class", "english"], categoryId: "education", language: "en", priority: 70, matchType: .keyword)
    add(["travel", "trip", "hotel", "hostel", "booking", "airbnb", "visa", "tour", "vacation", "holiday", "agoda", "booking.com", "air asia", "airasia", "thai airways"], categoryId: "travel", language: "en", priority: 70, matchType: .keyword)
    add(["beauty", "haircut", "barber", "salon", "nails", "massage", "spa", "skincare", "cosmetics", "cream", "shampoo"], categoryId: "beauty", language: "en", priority: 70, matchType: .keyword)
    add(["gift", "gifts", "present", "donation", "charity", "birthday"], categoryId: "gifts", language: "en", priority: 70, matchType: .keyword)
    add(["income", "salary", "paycheck", "payment", "freelance", "bonus", "cashback", "refund", "transfer received", "received", "paid"], categoryId: "income", language: "en", priority: 80, matchType: .keyword)
    add(["other", "misc", "random", "unknown"], categoryId: "other", language: "en", priority: 40, matchType: .keyword)

    return entries
}

private let parserStopwords: Set<String> = [
    "the", "and", "for", "with", "from", "this", "that",
    "мой", "мои", "моя", "мое", "на", "в", "с", "за", "от", "до", "по", "и",
    "ของ", "ค่า", "กับ", "จาก", "ไป",
    "de", "del", "la", "el", "los", "las", "para", "con", "por", "mi", "mis",
    "le", "la", "les", "de", "des", "du", "pour", "avec", "mon", "mes",
    "der", "die", "das", "und", "mit", "fur", "von", "mein", "meine",
    "do", "da", "de", "para", "com", "por", "meu", "minha",
    "の", "に", "を", "で", "へ", "と",
    "의", "에", "에서", "와", "과", "로",
    "的", "了", "在", "和", "买", "买了"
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
    "USD": ["dollar", "dollars", "us dollar", "us dollars", "buck", "bucks", "greenback", "доллар", "доллары", "бакс", "баксы", "дол", "dolar", "dolares", "dolares americanos", "dollar americain", "us$", "美元", "달러", "ドル"],
    "EUR": ["euro", "euros", "евро", "eur", "欧元", "유로"],
    "GBP": ["pound", "pounds", "british pound", "sterling", "фунт", "фунты", "британский фунт"],
    "JPY": ["yen", "japanese yen", "иена", "йена", "иены", "円"],
    "CNY": ["yuan", "yuan", "renminbi", "chinese yuan", "юань", "китайский юань", "人民币", "元"],
    "THB": ["baht", "thai baht", "бат", "баты", "батов", "тайский бат", "บาท"],
    "RUB": ["ruble", "rubles", "rouble", "roubles", "рубль", "рубли", "руб", "р"],
    "VND": ["dong", "dongs", "viet nam dong", "vietnam dong", "донг", "донги", "вьетнамский донг"],
    "USDT": ["tether", "tether usd", "tether usdt", "usd tether", "тезер", "тетер", "юсдт", "usdt", "テザー", "테더", "泰达币"],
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
    "KRW": ["won", "korean won", "вона", "корейская вона", "원"],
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
    let locales = [
        "en_US", "ru_RU", "th_TH",
        "es_ES", "fr_FR", "de_DE", "pt_PT",
        "ja_JP", "ko_KR", "zh_Hans_CN"
    ]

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

private extension String {
    var containsOnlyLetters: Bool {
        isEmpty == false && unicodeScalars.allSatisfy { CharacterSet.letters.contains($0) }
    }

    func containsNormalizedPhrase(_ phrase: String) -> Bool {
        guard phrase.isEmpty == false else { return false }
        if self == phrase { return true }
        if hasPrefix("\(phrase) ") { return true }
        if hasSuffix(" \(phrase)") { return true }
        return contains(" \(phrase) ")
    }
}

#if DEBUG
enum TransactionParserDebugSmokeCheck {
    private struct Case {
        let input: String
        let expectedType: TransactionType
        let expectedCurrencyCode: String?
        let expectedCategoryName: String?
        let expectedNote: String
    }

    private static var hasRun = false

    static func runIfNeeded() {
        guard hasRun == false else { return }
        hasRun = true

        let parser = TransactionParser()
        let cases: [Case] = [
            Case(input: "150 coffee usdt", expectedType: .expense, expectedCurrencyCode: "USDT", expectedCategoryName: "Food", expectedNote: "coffee"),
            Case(input: "20 comida usdt", expectedType: .expense, expectedCurrencyCode: "USDT", expectedCategoryName: "Food", expectedNote: "comida"),
            Case(input: "35 taxi eur", expectedType: .expense, expectedCurrencyCode: "EUR", expectedCategoryName: "Transport", expectedNote: "taxi"),
            Case(input: "500 salaire euro", expectedType: .income, expectedCurrencyCode: "EUR", expectedCategoryName: "Income", expectedNote: "salaire"),
            Case(input: "700 cliente fatura dolar", expectedType: .income, expectedCurrencyCode: "USD", expectedCategoryName: "Freelance", expectedNote: "cliente fatura"),
            Case(input: "1200 コーヒー 円", expectedType: .expense, expectedCurrencyCode: "JPY", expectedCategoryName: "Food", expectedNote: "コーヒー"),
            Case(input: "15000 택시 원", expectedType: .expense, expectedCurrencyCode: "KRW", expectedCategoryName: "Transport", expectedNote: "택시"),
            Case(input: "300 юсдт кофе", expectedType: .expense, expectedCurrencyCode: "USDT", expectedCategoryName: "Food", expectedNote: "кофе"),
            Case(input: "300 кофе", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Food", expectedNote: "кофе"),
            Case(input: "450 яндекс еда", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Delivery", expectedNote: "яндекс еда"),
            Case(input: "1200 пятерочка", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Groceries", expectedNote: "пятерочка"),
            Case(input: "700 кб", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Groceries", expectedNote: "кб"),
            Case(input: "250 такси", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Transport", expectedNote: "такси"),
            Case(input: "3000 зп", expectedType: .income, expectedCurrencyCode: nil, expectedCategoryName: "Income", expectedNote: "зп"),
            Case(input: "499 спотифай", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Subscriptions", expectedNote: "спотифай"),
            Case(input: "1200 аптека", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Health", expectedNote: "аптека"),
            Case(input: "1500 зал", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Fitness", expectedNote: "зал"),
            Case(input: "7000 аренда", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Home", expectedNote: "аренда"),
            Case(input: "120 coffee", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Food", expectedNote: "coffee"),
            Case(input: "450 grab food", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Delivery", expectedNote: "grab food"),
            Case(input: "120 grab bike", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Transport", expectedNote: "grab bike"),
            Case(input: "500 7/11", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Groceries", expectedNote: "7/11"),
            Case(input: "299 netflix", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Subscriptions", expectedNote: "netflix"),
            Case(input: "900 boots", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Health", expectedNote: "boots"),
            Case(input: "1500 gym", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Fitness", expectedNote: "gym"),
            Case(input: "2000 rent", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Home", expectedNote: "rent"),
            Case(input: "1000 lazada", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Shopping", expectedNote: "lazada"),
            Case(input: "grab food 300", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Delivery", expectedNote: "grab food"),
            Case(input: "grab bike 120", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Transport", expectedNote: "grab bike"),
            Case(input: "grab 120", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Transport", expectedNote: "grab"),
            Case(input: "самокат доставка 500", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Delivery", expectedNote: "самокат доставка"),
            Case(input: "самокат поездка 100", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Transport", expectedNote: "самокат поездка"),
            Case(input: "200 starbuks", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Food", expectedNote: "starbuks"),
            Case(input: "399 netflx", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Subscriptions", expectedNote: "netflx"),
            Case(input: "800 рестран", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Food", expectedNote: "рестран"),
            Case(input: "1000 аптекаа", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Health", expectedNote: "аптекаа"),
            Case(input: "500 somethingrandomword", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Other", expectedNote: "somethingrandomword"),
            Case(input: "100 abc", expectedType: .expense, expectedCurrencyCode: nil, expectedCategoryName: "Other", expectedNote: "abc")
        ]
        let categories = parserCategorySpecs.map {
            Category(name: $0.displayName, icon: $0.icon, colorHex: $0.colorHex)
        }

        for caseItem in cases {
            guard let result = parser.parse(
                input: caseItem.input,
                type: .expense,
                categories: categories,
                learnedAliases: []
            ) else {
                assertionFailure("TransactionParser smoke check failed to parse input: \(caseItem.input)")
                continue
            }

            if result.type != caseItem.expectedType {
                assertionFailure("TransactionParser smoke check wrong type for '\(caseItem.input)'. Expected \(caseItem.expectedType), got \(result.type)")
            }

            if result.detectedCurrencyCode != caseItem.expectedCurrencyCode {
                assertionFailure("TransactionParser smoke check wrong currency for '\(caseItem.input)'. Expected \(caseItem.expectedCurrencyCode ?? "nil"), got \(result.detectedCurrencyCode ?? "nil")")
            }

            let categoryName = result.previewCategory?.name
            if categoryName != caseItem.expectedCategoryName {
                assertionFailure("TransactionParser smoke check wrong category for '\(caseItem.input)'. Expected \(caseItem.expectedCategoryName ?? "nil"), got \(categoryName ?? "nil")")
            }

            if result.note.normalizedAliasPhrase() != caseItem.expectedNote.normalizedAliasPhrase() {
                assertionFailure("TransactionParser smoke check wrong note for '\(caseItem.input)'. Expected '\(caseItem.expectedNote)', got '\(result.note)'")
            }
        }
    }
}
#endif
