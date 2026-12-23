import SwiftUI
import Testing
@testable import EditReady

@Suite("Shortcut editor view")
@MainActor
struct ShortcutEditorViewTests {
    private func makeLoadedViewModel(settings: ShortcutSettings? = nil) async -> EditorViewModel {
        let harness = TestHarness()
        harness.shortcutSettingsRepository.settings = settings
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func rendersDefaultShortcuts() async {
        let viewModel = await makeLoadedViewModel()

        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutConflicts.isEmpty)
        #expect(viewModel.shortcutValidationMessage == nil)
        viewModel.tearDown()
    }

    @Test(arguments: ShortcutPreset.allCases)
    func rendersEachPreset(preset: ShortcutPreset) async {
        let viewModel = await makeLoadedViewModel(settings: ShortcutSettings(preset: preset))

        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutSettings.preset == preset)
        viewModel.tearDown()
    }

    @Test func rendersCustomizedBinding() async {
        let viewModel = await makeLoadedViewModel()

        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), to: .split)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.isShortcutOverridden(.split))
        viewModel.tearDown()
    }

    @Test func rendersValidationMessage() async {
        let viewModel = await makeLoadedViewModel()

        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "j")), to: .split)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutValidationMessage != nil)
        viewModel.tearDown()
    }

    @Test func rendersConflictBanner() async {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .space), for: .split)

        let viewModel = await makeLoadedViewModel(settings: settings)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutConflicts.count == 1)
        #expect(!viewModel.conflictingActions(for: .split).isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersConflictBannerWithValidationMessage() async {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .space), for: .split)

        let viewModel = await makeLoadedViewModel(settings: settings)
        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "j")), to: .undo)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutConflicts.count == 1)
        #expect(viewModel.shortcutValidationMessage != nil)
        viewModel.clearShortcutValidationMessage()
        #expect(viewModel.shortcutValidationMessage == nil)
        viewModel.tearDown()
    }

    @Test func rendersMultipleConflictGroups() async {
        var settings = ShortcutSettings()
        settings.setBinding(ShortcutBinding(key: .space), for: .split)
        settings.setBinding(ShortcutBinding(key: .init(character: "j")), for: .zoomIn)
        settings.setBinding(ShortcutBinding(key: .init(character: "j")), for: .zoomOut)

        let viewModel = await makeLoadedViewModel(settings: settings)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(viewModel.shortcutConflicts.count == 2)
        #expect(viewModel.conflictingActions(for: .zoomIn) == [.zoomOut])
        #expect(viewModel.conflictingActions(for: .playPause) == [.split])
        viewModel.tearDown()
    }

    @Test func rendersOverridesAcrossCategories() async {
        let viewModel = await makeLoadedViewModel()

        for (index, action) in EditorShortcutAction.allCases.enumerated() {
            let character = Character(UnicodeScalar(65 + index)!)
            await viewModel.assignShortcut(
                ShortcutBinding(key: .init(character: character), modifiers: [.command, .option]),
                to: action
            )
        }

        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(EditorShortcutAction.allCases.allSatisfy { viewModel.isShortcutOverridden($0) })
        #expect(viewModel.shortcutConflicts.isEmpty)
        #expect(viewModel.shortcutValidationMessage == nil)
        viewModel.tearDown()
    }

    private func waitUntil(_ condition: () -> Bool) {
        for _ in 0..<40 {
            if condition() { return }
            ViewHost.drainRunLoop(seconds: 0.05)
        }
    }




    @Test func rendersAfterResettingAnOverride() async {
        let viewModel = await makeLoadedViewModel()
        await viewModel.assignShortcut(ShortcutBinding(key: .init(character: "k"), modifiers: [.command]), to: .split)
        #expect(viewModel.isShortcutOverridden(.split))

        await viewModel.resetShortcut(for: .split)
        ViewHost.render(ShortcutEditorView(viewModel: viewModel))

        #expect(!viewModel.isShortcutOverridden(.split))
        #expect(viewModel.shortcutBinding(for: .split) == EditorShortcutAction.split.defaultBinding)
        viewModel.tearDown()
    }
}
