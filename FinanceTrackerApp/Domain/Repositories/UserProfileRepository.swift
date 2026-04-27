import Foundation

protocol UserProfileRepository: AnyObject {
    func get() -> UserProfile
    func save(_ userProfile: UserProfile)
}
