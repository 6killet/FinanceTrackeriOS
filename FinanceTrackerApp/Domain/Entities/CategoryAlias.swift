import Foundation

struct CategoryAlias: Identifiable, Equatable, Hashable {
    let id: UUID
    let phrase: String
    let categoryID: UUID

    init(
        id: UUID = UUID(),
        phrase: String,
        categoryID: UUID
    ) {
        self.id = id
        self.phrase = phrase
        self.categoryID = categoryID
    }
}
