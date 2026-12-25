import SwiftUI

struct ShortcutEditorView: View {
    let viewModel: EditorViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var recordingAction: EditorShortcutAction?
    @FocusState private var isRecorderFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            presetPicker
            searchField
            if let validationMessage = viewModel.shortcutValidationMessage {
                Text(validationMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
                    .accessibilityIdentifier("shortcuts.validation")
            }
            if !viewModel.shortcutConflicts.isEmpty {
                conflictBanner
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(ShortcutCategory.allCases) { category in
                        categorySection(category)
                    }
                }
                .padding(.vertical, 2)
            }
            footer
        }
        .padding(18)
        .frame(width: 540, height: 580)
        .background(ColorPalette.panelBackground)
        .focusable()
        .focused($isRecorderFocused)
        .onKeyPress(phases: .down) { press in
            handleKeyPress(press)
        }
    }

    private var header: some View {
        HStack {
            Label("Keyboard Shortcuts", systemImage: "keyboard")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("shortcuts.done")
        }
    }

    private var presetPicker: some View {
        Picker(
            "Preset",
            selection: Binding(
                get: { viewModel.shortcutSettings.preset },
                set: { preset in Task { await viewModel.selectShortcutPreset(preset) } }
            )
        ) {
            ForEach(ShortcutPreset.allCases) { preset in
                Text(preset.title).tag(preset)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityIdentifier("shortcuts.preset")
    }

    private var searchField: some View {
        TextField("Search actions or shortcuts", text: $searchText)
            .textFieldStyle(.plain)
            .font(Typography.body())
            .foregroundStyle(ColorPalette.textPrimary)
            .padding(8)
            .background(ColorPalette.surfaceBackground)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
            .accessibilityIdentifier("shortcuts.search")
    }

    private var conflictBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(ColorPalette.playhead)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(viewModel.shortcutConflicts) { conflict in
                    Text(
                        "\(conflict.binding.displayName) is bound to \(conflict.actions.map(\.title).joined(separator: ", "))"
                    )
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textPrimary)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.playhead.opacity(0.5)))
        .accessibilityIdentifier("shortcuts.conflicts")
    }

    @ViewBuilder
    private func categorySection(_ category: ShortcutCategory) -> some View {
        let actions = filteredActions(in: category)
        if !actions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(category.title.uppercased())
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                ForEach(actions) { action in
                    actionRow(action)
                }
            }
        }
    }

    private func actionRow(_ action: EditorShortcutAction) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(action.title)
                    .font(Typography.body())
                    .foregroundStyle(ColorPalette.textPrimary)
                if viewModel.isShortcutOverridden(action) {
                    Text("Customized")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.accent)
                }
            }
            Spacer(minLength: 8)
            if !viewModel.conflictingActions(for: action).isEmpty {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(ColorPalette.playhead)
                    .help("This shortcut is also used by another action")
                    .accessibilityHidden(true)
            }
            Button(recordingAction == action ? "Press keys…" : viewModel.shortcutBinding(for: action).displayName) {
                recordingAction = action
                isRecorderFocused = true
                viewModel.clearShortcutValidationMessage()
            }
            .buttonStyle(EditorButtonStyle(prominent: recordingAction == action))
            .accessibilityIdentifier("shortcuts.binding.\(action.rawValue)")
            Button("Reset", systemImage: "arrow.uturn.backward") {
                Task { await viewModel.resetShortcut(for: action) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .disabled(!viewModel.isShortcutOverridden(action))
            .help("Reset to the preset binding")
            .accessibilityIdentifier("shortcuts.reset.\(action.rawValue)")
        }
        .padding(10)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
    }

    private var footer: some View {
        Text(
            recordingAction == nil
                ? "Click a shortcut, then press the new key combination. Escape cancels."
                : "Recording \(recordingAction?.title ?? "")… press a key combination, Escape to cancel."
        )
        .font(Typography.caption())
        .foregroundStyle(ColorPalette.textSecondary)
    }

    private func filteredActions(in category: ShortcutCategory) -> [EditorShortcutAction] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return EditorShortcutAction.allCases.filter { action in
            guard action.category == category else { return false }
            guard !query.isEmpty else { return true }
            return action.title.lowercased().contains(query)
                || viewModel.shortcutBinding(for: action).displayName.lowercased().contains(query)
        }
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        guard let action = recordingAction else { return .ignored }
        if press.key == .escape {
            recordingAction = nil
            return .handled
        }
        let binding = ShortcutBinding(
            key: ShortcutKey(keyEquivalent: press.key),
            modifiers: press.modifiers.shortcutModifiers
        )
        recordingAction = nil
        Task { await viewModel.assignShortcut(binding, to: action) }
        return .handled
    }
}
