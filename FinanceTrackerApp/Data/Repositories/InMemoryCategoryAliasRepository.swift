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
        let normalizedPhrase = alias.phrase.normalizedAliasPhrase()

        if let index = aliases.firstIndex(where: { $0.phrase.normalizedAliasPhrase() == normalizedPhrase }) {
            aliases[index] = alias
        } else {
            aliases.append(alias)
        }
    }
}
