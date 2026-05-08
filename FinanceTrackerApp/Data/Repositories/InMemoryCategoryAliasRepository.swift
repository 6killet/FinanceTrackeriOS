import Foundation

final class InMemoryCategoryAliasRepository: CategoryAliasRepository {
    private var aliases: [CategoryAlias]

    init(aliases: [CategoryAlias] = []) {
        self.aliases = aliases
    }

    func getAll() -> [CategoryAlias] {
        aliases
    }

    func save(_ alias: CategoryAlias) {
        let safeAlias = CategoryAlias(
            id: alias.id,
            phrase: alias.phrase,
            categoryID: alias.categoryID
        )
        let normalizedPhrase = safeAlias.phrase.normalizedAliasPhrase()

        if let index = aliases.firstIndex(where: { $0.phrase.normalizedAliasPhrase() == normalizedPhrase }) {
            aliases[index] = safeAlias
        } else {
            guard aliases.count < CategoryAlias.maxAliases else { return }
            aliases.append(safeAlias)
        }
    }
}
