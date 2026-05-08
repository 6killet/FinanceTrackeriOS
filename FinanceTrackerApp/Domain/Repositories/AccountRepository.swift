import Foundation

protocol AccountRepository {
    func getAll() -> [Account]
    func insert(_ account: Account)
    func update(_ account: Account)
    func delete(id: String)
}
