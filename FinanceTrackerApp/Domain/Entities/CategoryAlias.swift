import Foundation

struct CategoryAlias: Identifiable, Equatable, Hashable {
    static let maxAliases = 1_000
    static let maxPhraseLength = 80

    let id: UUID
    let phrase: String
    let categoryID: UUID

    init(
        id: UUID = UUID(),
        phrase: String,
        categoryID: UUID
    ) {
        self.id = id
        self.phrase = phrase.trimmingCharacters(in: .whitespacesAndNewlines).limited(to: Self.maxPhraseLength)
        self.categoryID = categoryID
    }
}

private extension String {
    func limited(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        return String(prefix(maxLength))
    }
}
