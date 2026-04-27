import Foundation

protocol CategoryRepository: AnyObject {
    func getAll() -> [Category]
    func add(_ category: Category)
    func update(_ category: Category)
    func delete(id: UUID)
    func replaceAll(with categories: [Category])
}
