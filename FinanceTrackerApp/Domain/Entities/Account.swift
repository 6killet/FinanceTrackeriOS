import Foundation

struct Account: Identifiable, Equatable, Hashable {
    static let maxAccounts = 6
    static let maxNameLength = 20
    static let mainID = "main"
    static let extraID = "extra"
    static let reserveID = "reserve"
    static let systemIDs: Set<String> = [mainID, extraID, reserveID]

    let id: String
    let code: String
    let name: String
    let sortOrder: Int
    let isSystem: Bool
    let isActive: Bool
    let createdAt: Date
    let updatedAt: Date
    let deletedAt: Date?

    init(
        id: String,
        code: String,
        name: String,
        sortOrder: Int,
        isSystem: Bool,
        isActive: Bool,
        createdAt: Date,
        updatedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.code = code
        self.name = Self.normalizedName(name)
        self.sortOrder = sortOrder
        self.isSystem = isSystem
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    static var systemAccounts: [Account] {
        let now = Date()
        return [
            Account(id: mainID, code: "main", name: "Основной", sortOrder: 0, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil),
            Account(id: extraID, code: "extra", name: "Дополнительный", sortOrder: 1, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil),
            Account(id: reserveID, code: "reserve", name: "Запасной", sortOrder: 2, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil)
        ]
    }

    static func normalizedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).limited(to: maxNameLength)
    }
}

private extension String {
    func limited(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        return String(prefix(maxLength))
    }
}
