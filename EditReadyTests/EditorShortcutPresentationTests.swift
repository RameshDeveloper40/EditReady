import Foundation
import Testing
@testable import EditReady

@Suite("Shortcut presentation data")
struct EditorShortcutPresentationTests {
    @Test func modifierSymbolsCoverEveryModifier() {
        #expect(ShortcutModifier.control.symbol == "⌃")
        #expect(ShortcutModifier.option.symbol == "⌥")
        #expect(ShortcutModifier.shift.symbol == "⇧")
        #expect(ShortcutModifier.command.symbol == "⌘")
    }

    @Test func specialKeysHaveDisplayNames() {
        #expect(ShortcutKey.returnKey.displayName == "↩")
        #expect(ShortcutKey.escape.displayName == "⎋")
        #expect(ShortcutKey.leftArrow.displayName == "←")
        #expect(ShortcutKey.rightArrow.displayName == "→")
        #expect(ShortcutKey.upArrow.displayName == "↑")
        #expect(ShortcutKey.downArrow.displayName == "↓")
        #expect(ShortcutKey.tab.displayName == "⇥")
        #expect(ShortcutKey(character: "b").displayName == "B")
    }

    @Test func everyActionHasATitleAndCategory() {
        for action in EditorShortcutAction.allCases {
            #expect(!action.title.isEmpty)
        }
        #expect(EditorShortcutAction.importMedia.category == .media)
        #expect(EditorShortcutAction.undo.category == .editing)
        #expect(EditorShortcutAction.playPause.category == .playback)
        #expect(EditorShortcutAction.zoomIn.category == .view)
        #expect(EditorShortcutAction.export.category == .export)
    }

    @Test func presetSpecificBindings() {
        #expect(ShortcutPreset.finalCut.binding(for: .deleteSelection) == ShortcutBinding(key: .delete))
        #expect(
            ShortcutPreset.finalCut.binding(for: .export)
                == ShortcutBinding(key: .init(character: "e"), modifiers: [.command, .shift])
        )
        #expect(
            ShortcutPreset.premiere.binding(for: .split)
                == ShortcutBinding(key: .init(character: "k"), modifiers: [.command])
        )
        #expect(
            ShortcutPreset.premiere.binding(for: .export)
                == ShortcutBinding(key: .init(character: "m"), modifiers: [.command])
        )
        #expect(ShortcutPreset.premiere.binding(for: .zoomIn) == ShortcutBinding(key: .init(character: "=")))
        #expect(ShortcutPreset.premiere.binding(for: .zoomOut) == ShortcutBinding(key: .init(character: "-")))
    }

    @Test func allBindingsCoverEveryAction() {
        let settings = ShortcutSettings.default

        #expect(settings.allBindings.count == EditorShortcutAction.allCases.count)
        #expect(settings.allBindings[.split] == settings.binding(for: .split))
    }

    @Test func conflictIdentityCombinesBindingAndActions() {
        let conflict = ShortcutConflict(
            binding: ShortcutBinding(key: .init(character: "z"), modifiers: [.command]),
            actions: [.undo, .redo]
        )

        #expect(conflict.id == "⌘Zundo-redo")
    }
}
