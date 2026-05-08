import Foundation

struct Category: Identifiable, Equatable, Hashable {
    static let maxCategories = 20
    static let maxNameLength = 24

    let id: UUID
    let name: String
    let icon: String
    let colorHex: String

    init(
        id: UUID = UUID(),
        name: String,
        icon: String,
        colorHex: String = "#2A9D8F"
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines).limited(to: Self.maxNameLength)
        self.icon = icon
        self.colorHex = colorHex
    }

    var deletedAt: Date? {
        nil
    }
}

private extension String {
    func limited(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        return String(prefix(maxLength))
    }
}
