import Foundation

@main
struct TransactionParserAliasTests {
    private struct Case {
        let input: String
        let expectedType: TransactionType
        let expectedCategoryName: String
        let expectedNote: String
    }

    static func main() {
        let parser = TransactionParser()
        let categories = [
            Category(name: "Other", icon: "tag", colorHex: "#6D597A")
        ]
        let cases: [Case] = [
            Case(input: "300 кофе", expectedType: .expense, expectedCategoryName: "Food", expectedNote: "кофе"),
            Case(input: "450 яндекс еда", expectedType: .expense, expectedCategoryName: "Delivery", expectedNote: "яндекс еда"),
            Case(input: "1200 пятерочка", expectedType: .expense, expectedCategoryName: "Groceries", expectedNote: "пятерочка"),
            Case(input: "700 кб", expectedType: .expense, expectedCategoryName: "Groceries", expectedNote: "кб"),
            Case(input: "250 такси", expectedType: .expense, expectedCategoryName: "Transport", expectedNote: "такси"),
            Case(input: "3000 зп", expectedType: .income, expectedCategoryName: "Income", expectedNote: "зп"),
            Case(input: "499 спотифай", expectedType: .expense, expectedCategoryName: "Subscriptions", expectedNote: "спотифай"),
            Case(input: "1200 аптека", expectedType: .expense, expectedCategoryName: "Health", expectedNote: "аптека"),
            Case(input: "1500 зал", expectedType: .expense, expectedCategoryName: "Fitness", expectedNote: "зал"),
            Case(input: "7000 аренда", expectedType: .expense, expectedCategoryName: "Home", expectedNote: "аренда"),
            Case(input: "120 coffee", expectedType: .expense, expectedCategoryName: "Food", expectedNote: "coffee"),
            Case(input: "450 grab food", expectedType: .expense, expectedCategoryName: "Delivery", expectedNote: "grab food"),
            Case(input: "120 grab bike", expectedType: .expense, expectedCategoryName: "Transport", expectedNote: "grab bike"),
            Case(input: "500 7/11", expectedType: .expense, expectedCategoryName: "Groceries", expectedNote: "7/11"),
            Case(input: "299 netflix", expectedType: .expense, expectedCategoryName: "Subscriptions", expectedNote: "netflix"),
            Case(input: "900 boots", expectedType: .expense, expectedCategoryName: "Health", expectedNote: "boots"),
            Case(input: "1500 gym", expectedType: .expense, expectedCategoryName: "Fitness", expectedNote: "gym"),
            Case(input: "2000 rent", expectedType: .expense, expectedCategoryName: "Home", expectedNote: "rent"),
            Case(input: "1000 lazada", expectedType: .expense, expectedCategoryName: "Shopping", expectedNote: "lazada"),
            Case(input: "grab food 300", expectedType: .expense, expectedCategoryName: "Delivery", expectedNote: "grab food"),
            Case(input: "grab bike 120", expectedType: .expense, expectedCategoryName: "Transport", expectedNote: "grab bike"),
            Case(input: "grab 120", expectedType: .expense, expectedCategoryName: "Transport", expectedNote: "grab"),
            Case(input: "самокат доставка 500", expectedType: .expense, expectedCategoryName: "Delivery", expectedNote: "самокат доставка"),
            Case(input: "самокат поездка 100", expectedType: .expense, expectedCategoryName: "Transport", expectedNote: "самокат поездка"),
            Case(input: "200 starbuks", expectedType: .expense, expectedCategoryName: "Food", expectedNote: "starbuks"),
            Case(input: "399 netflx", expectedType: .expense, expectedCategoryName: "Subscriptions", expectedNote: "netflx"),
            Case(input: "800 рестран", expectedType: .expense, expectedCategoryName: "Food", expectedNote: "рестран"),
            Case(input: "1000 аптекаа", expectedType: .expense, expectedCategoryName: "Health", expectedNote: "аптекаа"),
            Case(input: "500 somethingrandomword", expectedType: .expense, expectedCategoryName: "Other", expectedNote: "somethingrandomword"),
            Case(input: "100 abc", expectedType: .expense, expectedCategoryName: "Other", expectedNote: "abc")
        ]

        for caseItem in cases {
            guard let result = parser.parse(
                input: caseItem.input,
                type: .expense,
                categories: categories,
                learnedAliases: []
            ) else {
                fail("Failed to parse input: \(caseItem.input)")
            }

            assertEqual(result.type, caseItem.expectedType, "type", caseItem.input)
            assertEqual(result.previewCategory?.name, caseItem.expectedCategoryName, "category", caseItem.input)
            assertEqual(result.note.normalizedAliasPhrase(), caseItem.expectedNote.normalizedAliasPhrase(), "note", caseItem.input)
        }

        print("TransactionParserAliasTests passed (\(cases.count) cases)")
    }

    private static func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ field: String, _ input: String) {
        guard actual == expected else {
            fail("Wrong \(field) for '\(input)'. Expected \(expected), got \(actual)")
        }
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("TransactionParserAliasTests failed: \(message)\n".utf8))
        exit(1)
    }
}
