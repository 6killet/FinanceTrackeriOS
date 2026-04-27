import Foundation

final class InMemoryUserProfileRepository: UserProfileRepository {
    private var userProfile: UserProfile

    init(userProfile: UserProfile) {
        self.userProfile = userProfile
    }

    func get() -> UserProfile {
        userProfile
    }

    func save(_ userProfile: UserProfile) {
        self.userProfile = userProfile
    }
}
