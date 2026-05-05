import Foundation

protocol AccountRepository {
    func getAll() -> [Account]
    func update(_ account: Account)
}
