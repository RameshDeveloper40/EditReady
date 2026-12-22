import AppKit
import SwiftUI

struct DebugSettingsView: View {
    @State private var viewModel: DebugLogsViewModel
    @Environment(\.dismiss) private var dismiss

    init(logExporting: any LogExporting) {
        _viewModel = State(initialValue: DebugLogsViewModel(logExporting: logExporting))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DEBUG LOGS")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Text("Captures everything the app logs with OSLog while it runs. Plain print output is not captured. Copy the logs and paste them into the chat, or save them to a file.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)

            ScrollView {
                Text(viewModel.logText.isEmpty ? "No logs captured yet." : viewModel.logText)
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .frame(height: 320)
            .background(ColorPalette.surfaceBackground)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ColorPalette.border))
            .accessibilityIdentifier("debug.logs")

            Text(viewModel.statusMessage)
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
                .accessibilityIdentifier("debug.status")

            HStack(spacing: 8) {
                Button("Capture Logs") {
                    Task { await viewModel.capture() }
                }
                .buttonStyle(EditorButtonStyle(prominent: true))
                .disabled(viewModel.isCapturing)
                .accessibilityIdentifier("debug.capture")

                Button("Copy") { viewModel.copyToClipboard() }
                    .buttonStyle(EditorButtonStyle())
                    .disabled(viewModel.logText.isEmpty)

                Button("Save…") { saveLogs() }
                    .buttonStyle(EditorButtonStyle())
                    .disabled(viewModel.logText.isEmpty)

                Spacer()

                Button("Done") { dismiss() }
                    .buttonStyle(EditorButtonStyle(prominent: true))
            }
        }
        .padding(18)
        .frame(width: 640)
        .background(ColorPalette.panelBackground)
    }

    private func saveLogs() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "EditReady-logs.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        viewModel.save(to: url)
    }
}
