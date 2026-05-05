import Foundation

struct Account: Identifiable, Equatable, Hashable {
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

    static var systemAccounts: [Account] {
        let now = Date()
        return [
            Account(id: mainID, code: "main", name: "Основной", sortOrder: 0, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil),
            Account(id: extraID, code: "extra", name: "Дополнительный", sortOrder: 1, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil),
            Account(id: reserveID, code: "reserve", name: "Запасной", sortOrder: 2, isSystem: true, isActive: false, createdAt: now, updatedAt: now, deletedAt: nil)
        ]
    }
}
