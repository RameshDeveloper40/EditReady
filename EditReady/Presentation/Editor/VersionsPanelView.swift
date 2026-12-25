import SwiftUI

struct VersionsPanelView: View {
    let viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var checkpointName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            checkpointField
            Divider().overlay(ColorPalette.border)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    versionSection(
                        title: "MANUAL CHECKPOINTS",
                        versions: viewModel.manualVersions,
                        emptyMessage: "No checkpoints yet. Name the current cut and save it."
                    )
                    versionSection(
                        title: "AUTOMATIC VERSIONS",
                        versions: viewModel.automaticVersions,
                        emptyMessage: "Automatic versions appear as you edit. The 20 newest are kept."
                    )
                }
                .padding(.vertical, 2)
            }
        }
        .padding(18)
        .frame(width: 440, height: 480)
        .background(ColorPalette.panelBackground)
    }

    private var header: some View {
        HStack {
            Label("Versions", systemImage: "clock.arrow.circlepath")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("versions.done")
        }
    }

    private var checkpointField: some View {
        HStack(spacing: 10) {
            TextField("Checkpoint name", text: $checkpointName)
                .textFieldStyle(.plain)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .padding(8)
                .background(ColorPalette.surfaceBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
                .onSubmit(saveCheckpoint)
                .accessibilityIdentifier("versions.nameField")
            Button("Save", action: saveCheckpoint)
                .buttonStyle(EditorButtonStyle(prominent: true))
                .disabled(trimmedCheckpointName.isEmpty)
                .accessibilityIdentifier("versions.save")
        }
    }

    private func versionSection(
        title: String,
        versions: [TimelineVersion],
        emptyMessage: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            if versions.isEmpty {
                Text(emptyMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            } else {
                ForEach(versions) { version in
                    versionRow(version)
                }
            }
        }
    }

    private func versionRow(_ version: TimelineVersion) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(version.name ?? "Automatic")
                    .font(Typography.body())
                    .foregroundStyle(ColorPalette.textPrimary)
                Text(
                    "\(version.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(version.timeline.clips.count) clips · \(version.timeline.duration.clockLabel)"
                )
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
            }
            Spacer(minLength: 8)
            Button("Restore", systemImage: "arrow.counterclockwise") {
                Task { await viewModel.restore(version: version) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Restore this version")
            .accessibilityIdentifier("versions.restore.\(version.id.uuidString)")
            Button("Delete", systemImage: "trash") {
                Task { await viewModel.deleteVersion(id: version.id) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Delete this version")
            .accessibilityIdentifier("versions.delete.\(version.id.uuidString)")
        }
        .padding(10)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
    }

    private var trimmedCheckpointName: String {
        checkpointName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveCheckpoint() {
        guard !trimmedCheckpointName.isEmpty else { return }
        let name = checkpointName
        Task {
            await viewModel.createCheckpoint(named: name)
            if viewModel.errorMessage == nil {
                checkpointName = ""
            }
        }
    }
}
