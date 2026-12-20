import Foundation

nonisolated struct DetectShortcutConflictsUseCase {
    func execute(settings: ShortcutSettings) -> [ShortcutConflict] {
        let grouped = Dictionary(grouping: settings.allBindings, by: \.value)
        return grouped
            .filter { $0.value.count > 1 }
            .map { binding, entries in
                ShortcutConflict(
                    binding: binding,
                    actions: entries.map(\.key).sorted { $0.rawValue < $1.rawValue }
                )
            }
            .sorted { $0.binding.displayName < $1.binding.displayName }
    }
}

nonisolated struct LoadShortcutSettingsUseCase {
    private let repository: any ShortcutSettingsRepository

    init(repository: any ShortcutSettingsRepository) {
        self.repository = repository
    }

    func execute() async throws -> ShortcutSettings {
        try await repository.load() ?? .default
    }
}

nonisolated struct SaveShortcutSettingsUseCase {
    private let repository: any ShortcutSettingsRepository

    init(repository: any ShortcutSettingsRepository) {
        self.repository = repository
    }

    func execute(_ settings: ShortcutSettings) async throws {
        try await repository.save(settings)
    }
}
