import Foundation

final class InMemoryCategoryRepository: CategoryRepository {
    private var categories: [Category]

    init(categories: [Category] = []) {
        self.categories = categories
    }

    func getAll() -> [Category] {
        categories
    }

    func add(_ category: Category) {
        categories.append(category)
    }

    func update(_ category: Category) {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else { return }
        categories[index] = category
    }

    func delete(id: UUID) {
        categories.removeAll { $0.id == id }
    }

    func replaceAll(with categories: [Category]) {
        self.categories = categories
    }
}
