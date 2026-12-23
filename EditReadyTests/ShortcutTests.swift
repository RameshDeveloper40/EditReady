import Foundation
import SwiftUI
import Testing
@testable import EditReady

@MainActor
final class StubShortcutSettingsRepository: ShortcutSettingsRepository {
    var settings: ShortcutSettings?
    var savedSettings: [ShortcutSettings] = []
    var loadError: Error?
    var saveError: Error?

    @MainActor
    func load() async throws -> ShortcutSettings? {
        if let loadError { throw loadError }
        return settings
    }

    @MainActor
    func save(_ settings: ShortcutSettings) async throws {
        if let saveError { throw saveError }
        savedSettings.append(settings)
        self.settings = settings
    }
}

private struct ShortcutTestError: LocalizedError {
    var errorDescription: String? { "Shortcut save failed" }
}

@Suite("Shortcut bindings")
struct ShortcutBindingTests {
    @Test func displayNameUsesCanonicalModifierOrder() {
        let binding = ShortcutBinding(
            key: .init(character: "z"),
            modifiers: [.shift, .command]
        )
        #expect(binding.displayName == "⇧⌘Z")
    }

    @Test func displayNameShowsSpecialKeys() {
        #expect(ShortcutBinding(key: .delete, modifiers: [.command]).displayName == "⌘⌫")
        #expect(ShortcutBinding(key: .space).displayName == "Space")
    }

    @Test func defaultBindingsAreUnique() {
        let bindings = EditorShortcutAction.allCases.map(\.defaultBinding)
        #expect(Set(bindings).count == bindings.count)
    }

    @Test func everyActionHasAPresetBinding() {
        for preset in ShortcutPreset.allCases {
            for action in EditorShortcutAction.allCases {
                #expect(!preset.binding(for: action).displayName.isEmpty)
            }
        }
    }

    @Test func presetsDifferFromEditReadyDefaults() {
        #expect(ShortcutPreset.finalCut.binding(for: .export) != ShortcutPreset.editReady.binding(for: .export))
        #expect(ShortcutPreset.premiere.binding(for: .split) != ShortcutPreset.editReady.binding(for: .split))
        #expect(ShortcutPreset.premiere.binding(for: .zoomIn) != ShortcutPreset.editReady.binding(for: .zoomIn))
    }

    @Test func keyEquivalentRoundTripsLettersAndSpecials() {
        for key in [ShortcutKey(character: "b"), .delete, .space, .leftArrow, .returnKey] {
            #expect(ShortcutKey(keyEquivalent: key.keyEquivalent) == key)
        }
    }

    @Test func eventModifiersRoundTrip() {
        let modifiers: Set<ShortcutModifier> = [.command, .shift]
        let binding = ShortcutBinding(key: .init(character: "z"), modifiers: modifiers)
        #expect(binding.eventModifiers.shortcutModifiers == modifiers)
    }

    @Test func eventModifierInitMapsSingleModifiersOnly() {
        #expect(ShortcutModifier(eventModifier: .command) == .command)
        #expect(ShortcutModifier(eventModifier: .shift) == .shift)
        #expect(ShortcutModifier(eventModifier: .option) == .option)
        #expect(ShortcutModifier(eventModifier: .control) == .control)
        #expect(ShortcutModifier(eventModifier: [.command, .shift]) == nil)
        #expect(ShortcutModifier(eventModifier: .capsLock) == nil)
    }

    @Test func modifierIdentifiersMatchRawValues() {
        #expect(ShortcutModifier.allCases.allSatisfy { $0.id == $0.rawValue })
    }
}

@Suite("Shortcut settings")
struct ShortcutSettingsTests {
    @Test func customBindingOverridesPreset() {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), for: .split)
        #expect(settings.binding(for: .split) == ShortcutBinding(key: .init(character: "k"), modifiers: [.command]))
        #expect(settings.overrides[.split] != nil)
    }

    @Test func bindingEqualToPresetClearsOverride() {
        var settings = ShortcutSettings()
        let presetBinding = ShortcutPreset.editReady.binding(for: .split)
        settings.setBinding(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), for: .split)
        settings.setBinding(presetBinding, for: .split)
        #expect(settings.overrides[.split] == nil)
        #expect(settings.binding(for: .split) == presetBinding)
    }

    @Test func nilBindingResetsToPreset() {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), for: .split)
        settings.setBinding(nil, for: .split)
        #expect(settings.binding(for: .split) == ShortcutPreset.editReady.binding(for: .split))
    }

    @Test func selectingPresetClearsOverrides() {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), for: .split)
        settings.selectPreset(.premiere)
        #expect(settings.preset == .premiere)
        #expect(settings.overrides.isEmpty)
        #expect(settings.binding(for: .split) == ShortcutPreset.premiere.binding(for: .split))
    }

    @Test func settingsRoundTripThroughJSON() throws {
        var settings = ShortcutSettings(preset: .finalCut)
        settings.setBinding(ShortcutBinding(key: .init(character: "j"), modifiers: [.option]), for: .undo)
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(ShortcutSettings.self, from: data)
        #expect(decoded == settings)
    }
}

@Suite("Shortcut conflicts")
struct ShortcutConflictTests {
    @Test func duplicateBindingsAreGrouped() {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutPreset.finalCut.binding(for: .split), for: .deleteSelection)
        let conflicts = DetectShortcutConflictsUseCase().execute(settings: settings)
        #expect(conflicts.count == 1)
        #expect(conflicts.first?.actions == [.split, .deleteSelection].sorted { $0.rawValue < $1.rawValue })
    }

    @Test func unmodifiedLetterIsRejected() {
        let binding = ShortcutBinding(key: .init(character: "j"))
        #expect(throws: ShortcutValidationError.missingModifier) {
            try ValidateShortcutBindingUseCase().execute(binding, for: .split, settings: .default)
        }
    }

    @Test func allowlistedUnmodifiedKeysAreAccepted() {
        let binding = ShortcutBinding(key: .space)
        #expect(throws: Never.self) {
            try ValidateShortcutBindingUseCase().execute(binding, for: .playPause, settings: .default)
        }
    }

    @Test func bindingUsedByAnotherActionIsRejected() {
        let existing = ShortcutSettings.default.binding(for: .undo)
        #expect(throws: ShortcutValidationError.conflict(action: .undo)) {
            try ValidateShortcutBindingUseCase().execute(existing, for: .split, settings: .default)
        }
    }

    @Test func uniqueModifiedBindingIsAccepted() {
        let binding = ShortcutBinding(key: .init(character: "j"), modifiers: [.command, .option])
        #expect(throws: Never.self) {
            try ValidateShortcutBindingUseCase().execute(binding, for: .split, settings: .default)
        }
    }

    @Test func uniqueBindingsHaveNoConflicts() {
        let conflicts = DetectShortcutConflictsUseCase().execute(settings: .default)
        #expect(conflicts.isEmpty)
    }
}

@Suite("Shortcut persistence")
@MainActor
struct ShortcutPersistenceTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "shortcut-tests-\(UUID().uuidString)")!
    }

    @Test func settingsRoundTripThroughUserDefaults() async throws {
        let defaults = makeDefaults()
        let repository = UserDefaultsShortcutSettingsRepository(userDefaults: defaults)
        #expect(try await repository.load() == nil)

        var settings = ShortcutSettings(preset: .premiere)
        settings.setBinding(ShortcutBinding(key: .init(character: "q")), for: .playPause)
        try await repository.save(settings)

        let reloaded = try await UserDefaultsShortcutSettingsRepository(userDefaults: defaults).load()
        #expect(reloaded == settings)
    }

    @Test func corruptDataThrowsDescriptiveError() async {
        let defaults = makeDefaults()
        defaults.set(Data("not json".utf8), forKey: "editor.shortcutSettings")
        let repository = UserDefaultsShortcutSettingsRepository(userDefaults: defaults)
        await #expect(throws: ShortcutSettingsError.self) {
            try await repository.load()
        }
    }
}

@Suite("Shortcut editor flow")
@MainActor
struct ShortcutEditorFlowTests {
    @Test func loadAppliesSavedSettings() async {
        var saved = ShortcutSettings(preset: .premiere)
        saved.setBinding(ShortcutBinding(key: .init(character: "p")), for: .playPause)
        let harness = TestHarness()
        harness.shortcutSettingsRepository.settings = saved
        let viewModel = harness.makeViewModel()

        await viewModel.load()

        #expect(viewModel.shortcutSettings == saved)
        #expect(viewModel.shortcutConflicts.isEmpty)
        viewModel.tearDown()
    }

    @Test func loadFailureIsReported() async {
        let harness = TestHarness()
        harness.shortcutSettingsRepository.loadError = ShortcutTestError()
        let viewModel = harness.makeViewModel()

        await viewModel.loadShortcutSettings()

        #expect(viewModel.errorMessage == "Shortcut save failed")
        viewModel.tearDown()
    }

    @Test func assignShortcutPersistsAndUpdates() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let binding = ShortcutBinding(key: .init(character: "k"), modifiers: [.command])

        await viewModel.assignShortcut(binding, to: .split)

        #expect(viewModel.shortcutBinding(for: .split) == binding)
        #expect(harness.shortcutSettingsRepository.settings?.binding(for: .split) == binding)
        viewModel.tearDown()
    }

    @Test func assignConflictIsRejectedWithMessage() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let previous = viewModel.shortcutSettings

        await viewModel.assignShortcut(viewModel.shortcutBinding(for: .undo), to: .split)

        #expect(viewModel.shortcutSettings == previous)
        #expect(viewModel.shortcutBinding(for: .split) != viewModel.shortcutBinding(for: .undo))
        #expect(viewModel.shortcutValidationMessage?.contains("Undo") == true)
        #expect(viewModel.shortcutConflicts.isEmpty)
        viewModel.tearDown()
    }

    @Test func saveFailureKeepsPreviousSettings() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let previous = viewModel.shortcutSettings
        harness.shortcutSettingsRepository.saveError = ShortcutTestError()

        await viewModel.assignShortcut(
            ShortcutBinding(key: .init(character: "k"), modifiers: [.command]),
            to: .split
        )

        #expect(viewModel.shortcutSettings == previous)
        #expect(viewModel.errorMessage == "Shortcut save failed")
        viewModel.tearDown()
    }

    @Test func selectingPresetPersistsAndClearsOverrides() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "k")), to: .split)

        await viewModel.selectShortcutPreset(.premiere)

        #expect(viewModel.shortcutSettings.preset == .premiere)
        #expect(viewModel.shortcutSettings.overrides.isEmpty)
        #expect(harness.shortcutSettingsRepository.settings?.preset == .premiere)
        viewModel.tearDown()
    }

    @Test func resetShortcutRestoresPresetBinding() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let presetBinding = viewModel.shortcutBinding(for: .split)
        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "k")), to: .split)

        await viewModel.resetShortcut(for: .split)

        #expect(viewModel.shortcutBinding(for: .split) == presetBinding)
        #expect(!viewModel.isShortcutOverridden(.split))
        viewModel.tearDown()
    }
}
