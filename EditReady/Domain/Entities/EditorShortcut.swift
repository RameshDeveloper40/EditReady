import Foundation

nonisolated enum ShortcutModifier: String, CaseIterable, Codable, Sendable, Identifiable {
    case control
    case option
    case shift
    case command

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .control: return "⌃"
        case .option: return "⌥"
        case .shift: return "⇧"
        case .command: return "⌘"
        }
    }
}

nonisolated struct ShortcutKey: RawRepresentable, Hashable, Codable, Sendable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }

    init(character: Character) {
        self.rawValue = String(character).lowercased()
    }

    static let delete = ShortcutKey(rawValue: "delete")
    static let space = ShortcutKey(rawValue: "space")
    static let returnKey = ShortcutKey(rawValue: "return")
    static let escape = ShortcutKey(rawValue: "escape")
    static let leftArrow = ShortcutKey(rawValue: "leftArrow")
    static let rightArrow = ShortcutKey(rawValue: "rightArrow")
    static let upArrow = ShortcutKey(rawValue: "upArrow")
    static let downArrow = ShortcutKey(rawValue: "downArrow")
    static let tab = ShortcutKey(rawValue: "tab")

    var displayName: String {
        switch self {
        case .delete: return "⌫"
        case .space: return "Space"
        case .returnKey: return "↩"
        case .escape: return "⎋"
        case .leftArrow: return "←"
        case .rightArrow: return "→"
        case .upArrow: return "↑"
        case .downArrow: return "↓"
        case .tab: return "⇥"
        default: return rawValue.uppercased()
        }
    }
}

nonisolated struct ShortcutBinding: Hashable, Codable, Sendable {
    var key: ShortcutKey
    var modifiers: Set<ShortcutModifier>

    init(key: ShortcutKey, modifiers: Set<ShortcutModifier> = []) {
        self.key = key
        self.modifiers = modifiers
    }

    var orderedModifiers: [ShortcutModifier] {
        ShortcutModifier.allCases.filter { modifiers.contains($0) }
    }

    var displayName: String {
        orderedModifiers.map(\.symbol).joined() + key.displayName
    }
}

nonisolated enum ShortcutCategory: String, CaseIterable, Identifiable, Sendable {
    case media
    case editing
    case playback
    case view
    case export

    var id: String { rawValue }

    var title: String {
        switch self {
        case .media: return "Media"
        case .editing: return "Editing"
        case .playback: return "Playback"
        case .view: return "View"
        case .export: return "Export"
        }
    }
}

nonisolated enum EditorShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case importMedia
    case undo
    case redo
    case split
    case deleteSelection
    case selectAll
    case zoomIn
    case zoomOut
    case playPause
    case export

    var id: String { rawValue }

    var title: String {
        switch self {
        case .importMedia: return "Import Media"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .split: return "Split at Playhead"
        case .deleteSelection: return "Delete Selection"
        case .selectAll: return "Select All Clips"
        case .zoomIn: return "Zoom In"
        case .zoomOut: return "Zoom Out"
        case .playPause: return "Play or Pause"
        case .export: return "Export Video"
        }
    }

    var category: ShortcutCategory {
        switch self {
        case .importMedia: return .media
        case .undo, .redo, .split, .deleteSelection, .selectAll: return .editing
        case .playPause: return .playback
        case .zoomIn, .zoomOut: return .view
        case .export: return .export
        }
    }

    var defaultBinding: ShortcutBinding {
        switch self {
        case .importMedia: return ShortcutBinding(key: .init(character: "i"), modifiers: [.command])
        case .undo: return ShortcutBinding(key: .init(character: "z"), modifiers: [.command])
        case .redo: return ShortcutBinding(key: .init(character: "z"), modifiers: [.command, .shift])
        case .split: return ShortcutBinding(key: .init(character: "b"), modifiers: [.command])
        case .deleteSelection: return ShortcutBinding(key: .delete, modifiers: [.command])
        case .selectAll: return ShortcutBinding(key: .init(character: "a"), modifiers: [.command])
        case .zoomIn: return ShortcutBinding(key: .init(character: "="), modifiers: [.command])
        case .zoomOut: return ShortcutBinding(key: .init(character: "-"), modifiers: [.command])
        case .playPause: return ShortcutBinding(key: .space)
        case .export: return ShortcutBinding(key: .init(character: "e"), modifiers: [.command])
        }
    }
}

nonisolated enum ShortcutPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case editReady
    case finalCut
    case premiere

    var id: String { rawValue }

    var title: String {
        switch self {
        case .editReady: return "EditReady"
        case .finalCut: return "Final Cut Pro"
        case .premiere: return "Premiere Pro"
        }
    }

    func binding(for action: EditorShortcutAction) -> ShortcutBinding {
        switch (self, action) {
        case (.finalCut, .deleteSelection):
            return ShortcutBinding(key: .delete)
        case (.finalCut, .export):
            return ShortcutBinding(key: .init(character: "e"), modifiers: [.command, .shift])
        case (.premiere, .split):
            return ShortcutBinding(key: .init(character: "k"), modifiers: [.command])
        case (.premiere, .export):
            return ShortcutBinding(key: .init(character: "m"), modifiers: [.command])
        case (.premiere, .zoomIn):
            return ShortcutBinding(key: .init(character: "="))
        case (.premiere, .zoomOut):
            return ShortcutBinding(key: .init(character: "-"))
        default:
            return action.defaultBinding
        }
    }
}

nonisolated struct ShortcutSettings: Equatable, Codable, Sendable {
    static let `default` = ShortcutSettings()

    var preset: ShortcutPreset
    var overrides: [EditorShortcutAction: ShortcutBinding]

    init(preset: ShortcutPreset = .editReady, overrides: [EditorShortcutAction: ShortcutBinding] = [:]) {
        self.preset = preset
        self.overrides = overrides
    }

    func binding(for action: EditorShortcutAction) -> ShortcutBinding {
        overrides[action] ?? preset.binding(for: action)
    }

    var allBindings: [EditorShortcutAction: ShortcutBinding] {
        Dictionary(uniqueKeysWithValues: EditorShortcutAction.allCases.map { ($0, binding(for: $0)) })
    }

    mutating func setBinding(_ binding: ShortcutBinding?, for action: EditorShortcutAction) {
        if let binding, binding != preset.binding(for: action) {
            overrides[action] = binding
        } else {
            overrides[action] = nil
        }
    }

    mutating func selectPreset(_ newPreset: ShortcutPreset) {
        preset = newPreset
        overrides.removeAll()
    }
}

nonisolated struct ShortcutConflict: Equatable, Identifiable, Sendable {
    let binding: ShortcutBinding
    let actions: [EditorShortcutAction]

    var id: String { binding.displayName + actions.map(\.rawValue).joined(separator: "-") }
}
