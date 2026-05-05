import Foundation

final class InMemoryAccountRepository: AccountRepository {
    private var accounts: [Account]

    init(accounts: [Account] = Account.systemAccounts) {
        self.accounts = accounts.sorted { $0.sortOrder < $1.sortOrder }
    }

    func getAll() -> [Account] {
        accounts.sorted { $0.sortOrder < $1.sortOrder }
    }

    func update(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        accounts[index] = account
    }
}
