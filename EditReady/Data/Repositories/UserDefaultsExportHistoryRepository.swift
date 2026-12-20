import Foundation

nonisolated enum ExportHistoryError: LocalizedError {
    case unreadable(reason: String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Saved export history could not be read: \(reason)"
        }
    }
}

final class UserDefaultsExportHistoryRepository: ExportHistoryRepository {
    private static let storageKey = "editor.exportHistory"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    @MainActor
    func loadJobs() async throws -> [ExportJob] {
        guard let data = defaults.data(forKey: Self.storageKey) else { return [] }
        do {
            return try JSONDecoder().decode([ExportJob].self, from: data)
        } catch {
            throw ExportHistoryError.unreadable(reason: error.localizedDescription)
        }
    }

    @MainActor
    func saveJobs(_ jobs: [ExportJob]) async throws {
        defaults.set(try JSONEncoder().encode(jobs), forKey: Self.storageKey)
    }
}
