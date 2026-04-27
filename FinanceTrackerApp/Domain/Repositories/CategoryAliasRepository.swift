import Foundation

protocol CategoryAliasRepository: AnyObject {
    func getAll() -> [CategoryAlias]
    func save(_ alias: CategoryAlias)
}
