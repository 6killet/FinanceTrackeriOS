import Foundation

final class InMemoryStreakRepository: StreakRepository {
    private var streak: Streak

    init(streak: Streak = Streak()) {
        self.streak = streak
    }

    func get() -> Streak {
        streak
    }

    func save(_ streak: Streak) {
        self.streak = streak
    }
}
