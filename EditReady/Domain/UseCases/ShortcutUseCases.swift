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

nonisolated enum ShortcutValidationError: LocalizedError, Equatable {
    case missingModifier
    case conflict(action: EditorShortcutAction)

    var errorDescription: String? {
        switch self {
        case .missingModifier:
            return "Shortcuts need at least one modifier key (⌘, ⌥, ⌃ or ⇧) unless they are a space or arrow key."
        case .conflict(let action):
            return "\(action.title) already uses that shortcut. Choose another key or reset the other action first."
        }
    }
}

nonisolated struct ValidateShortcutBindingUseCase {
    static let allowedUnmodifiedKeys: Set<ShortcutKey> = [
        .space, .leftArrow, .rightArrow, .upArrow, .downArrow, .returnKey, .delete, .tab
    ]

    func execute(
        _ binding: ShortcutBinding,
        for action: EditorShortcutAction,
        settings: ShortcutSettings
    ) throws {
        guard !binding.modifiers.isEmpty || Self.allowedUnmodifiedKeys.contains(binding.key) else {
            throw ShortcutValidationError.missingModifier
        }
        if let conflictingAction = EditorShortcutAction.allCases.first(where: {
            $0 != action && settings.binding(for: $0) == binding
        }) {
            throw ShortcutValidationError.conflict(action: conflictingAction)
        }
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
