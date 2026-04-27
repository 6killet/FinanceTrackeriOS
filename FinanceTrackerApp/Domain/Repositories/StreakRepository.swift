import Foundation

protocol StreakRepository: AnyObject {
    func get() -> Streak
    func save(_ streak: Streak)
}
