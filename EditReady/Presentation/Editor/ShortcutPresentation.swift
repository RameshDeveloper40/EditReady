import SwiftUI

extension ShortcutKey {
    var keyEquivalent: KeyEquivalent {
        switch self {
        case .delete: return .delete
        case .space: return .space
        case .returnKey: return .return
        case .escape: return .escape
        case .leftArrow: return .leftArrow
        case .rightArrow: return .rightArrow
        case .upArrow: return .upArrow
        case .downArrow: return .downArrow
        case .tab: return .tab
        default:
            return KeyEquivalent(Character(rawValue))
        }
    }

    init(keyEquivalent: KeyEquivalent) {
        switch keyEquivalent {
        case .delete: self = .delete
        case .space: self = .space
        case .return: self = .returnKey
        case .escape: self = .escape
        case .leftArrow: self = .leftArrow
        case .rightArrow: self = .rightArrow
        case .upArrow: self = .upArrow
        case .downArrow: self = .downArrow
        case .tab: self = .tab
        default:
            self.init(character: keyEquivalent.character)
        }
    }
}

extension ShortcutModifier {
    var eventModifier: EventModifiers {
        switch self {
        case .command: return .command
        case .shift: return .shift
        case .option: return .option
        case .control: return .control
        }
    }

    init?(eventModifier: EventModifiers) {
        switch eventModifier {
        case .command: self = .command
        case .shift: self = .shift
        case .option: self = .option
        case .control: self = .control
        default: return nil
        }
    }
}

extension ShortcutBinding {
    var keyEquivalent: KeyEquivalent { key.keyEquivalent }

    var eventModifiers: EventModifiers {
        modifiers.reduce(into: EventModifiers()) { result, modifier in
            result.insert(modifier.eventModifier)
        }
    }
}

extension EventModifiers {
    var shortcutModifiers: Set<ShortcutModifier> {
        var result: Set<ShortcutModifier> = []
        for modifier in [ShortcutModifier.command, .shift, .option, .control]
        where contains(modifier.eventModifier) {
            result.insert(modifier)
        }
        return result
    }
}

extension View {
    func keyboardShortcut(for action: EditorShortcutAction, in viewModel: EditorViewModel) -> some View {
        let binding = viewModel.shortcutBinding(for: action)
        return keyboardShortcut(binding.keyEquivalent, modifiers: binding.eventModifiers)
    }
}
