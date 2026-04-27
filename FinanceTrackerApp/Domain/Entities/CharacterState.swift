import Foundation

struct CharacterState: Equatable, Hashable {
    enum Mood: String, Equatable, Hashable {
        case good
        case neutral
        case bad
    }

    let message: String
    let mood: Mood
}
