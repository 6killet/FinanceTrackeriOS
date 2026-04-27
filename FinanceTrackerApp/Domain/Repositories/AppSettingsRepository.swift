import Foundation

protocol AppSettingsRepository: AnyObject {
    func get() -> PersistedAppSettings
    func save(_ settings: PersistedAppSettings)
    func getValue(for key: String) -> String?
    func saveValue(_ value: String?, for key: String)
}
