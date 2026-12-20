import Foundation

extension EditorViewModel {
    func shortcutBinding(for action: EditorShortcutAction) -> ShortcutBinding {
        shortcutSettings.binding(for: action)
    }

    func isShortcutOverridden(_ action: EditorShortcutAction) -> Bool {
        shortcutSettings.overrides[action] != nil
    }

    func conflictingActions(for action: EditorShortcutAction) -> [EditorShortcutAction] {
        let binding = shortcutBinding(for: action)
        return shortcutConflicts.first { $0.binding == binding }?.actions.filter { $0 != action } ?? []
    }

    func loadShortcutSettings() async {
        do {
            let settings = try await loadShortcutSettingsUseCase.execute()
            editShortcutSettings { $0 = settings }
            refreshShortcutConflicts()
        } catch {
            present(error)
        }
    }

    func assignShortcut(_ binding: ShortcutBinding, to action: EditorShortcutAction) async {
        do {
            try ValidateShortcutBindingUseCase().execute(binding, for: action, settings: shortcutSettings)
        } catch {
            shortcutValidationMessage = error.localizedDescription
            return
        }
        shortcutValidationMessage = nil
        var updated = shortcutSettings
        updated.setBinding(binding, for: action)
        await persistShortcutSettings(updated)
    }

    func clearShortcutValidationMessage() {
        shortcutValidationMessage = nil
    }

    func resetShortcut(for action: EditorShortcutAction) async {
        var updated = shortcutSettings
        updated.setBinding(nil, for: action)
        await persistShortcutSettings(updated)
    }

    func selectShortcutPreset(_ preset: ShortcutPreset) async {
        var updated = shortcutSettings
        updated.selectPreset(preset)
        await persistShortcutSettings(updated)
    }

    private func persistShortcutSettings(_ settings: ShortcutSettings) async {
        do {
            try await saveShortcutSettingsUseCase.execute(settings)
            editShortcutSettings { $0 = settings }
            refreshShortcutConflicts()
        } catch {
            present(error)
        }
    }

    private func refreshShortcutConflicts() {
        setShortcutConflicts(DetectShortcutConflictsUseCase().execute(settings: shortcutSettings))
    }
}
