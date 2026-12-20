import Foundation

nonisolated enum ShortcutSettingsError: LocalizedError {
    case unreadable(reason: String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Saved keyboard shortcuts could not be read: \(reason)"
        }
    }
}

final class UserDefaultsShortcutSettingsRepository: ShortcutSettingsRepository {
    private static let storageKey = "editor.shortcutSettings"

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    @MainActor
    func load() async throws -> ShortcutSettings? {
        guard let data = userDefaults.data(forKey: Self.storageKey) else { return nil }
        do {
            return try JSONDecoder().decode(ShortcutSettings.self, from: data)
        } catch {
            throw ShortcutSettingsError.unreadable(reason: error.localizedDescription)
        }
    }

    @MainActor
    func save(_ settings: ShortcutSettings) async throws {
        let data = try JSONEncoder().encode(settings)
        userDefaults.set(data, forKey: Self.storageKey)
    }
}
