import SwiftUI

struct ProjectNameField: View {
    let name: String
    let onRename: (String) -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("Project name", text: $draft)
            .textFieldStyle(.plain)
            .font(Typography.heading())
            .foregroundStyle(ColorPalette.textPrimary)
            .focused($isFocused)
            .frame(minWidth: 80, idealWidth: 180, maxWidth: 320)
            .onAppear { draft = name }
            .onSubmit(commit)
            .onChange(of: isFocused) { _, focused in
                if !focused { commit() }
            }
            .onChange(of: name) { _, newName in
                if !isFocused { draft = newName }
            }
            .accessibilityLabel("Project name")
            .accessibilityIdentifier("project.nameField")
            .help("Click to rename the project")
    }

    private func commit() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != name else {
            draft = name
            return
        }
        onRename(trimmed)
    }
}
