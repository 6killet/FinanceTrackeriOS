import Foundation

final class InMemoryAccountRepository: AccountRepository {
    private var accounts: [Account]

    init(accounts: [Account] = Account.systemAccounts) {
        self.accounts = accounts.sorted { $0.sortOrder < $1.sortOrder }
    }

    func getAll() -> [Account] {
        accounts.sorted { $0.sortOrder < $1.sortOrder }
    }

    func insert(_ account: Account) {
        guard accounts.contains(where: { $0.id == account.id }) == false else { return }
        accounts.append(account)
    }

    func update(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index] = account
    }

    func delete(id: String) {
        accounts.removeAll { $0.id == id }
    }
}
