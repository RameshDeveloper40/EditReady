import AppKit
import SwiftUI

struct MCPSettingsView: View {
    @Bindable var service: MCPService
    @Environment(\.dismiss) private var dismiss
    @State private var portText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MCP SERVER")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Text("Let external agents (Claude Code, Codex, Cursor and more) edit this project over the Model Context Protocol. The server listens on this Mac only, every request needs the token below, and every edit is a normal undoable timeline edit.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)

            Toggle("Enable MCP server", isOn: enabledBinding)
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityIdentifier("mcp.enabled")

            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(service.status.title)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .accessibilityIdentifier("mcp.status")
                Spacer()
                HStack(spacing: 6) {
                    Text("PORT")
                        .font(Typography.sectionHeader())
                        .foregroundStyle(ColorPalette.textSecondary)
                    TextField("8765", text: $portText)
                        .textFieldStyle(.plain)
                        .font(Typography.mono())
                        .frame(width: 64)
                        .padding(6)
                        .background(ColorPalette.surfaceBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ColorPalette.border))
                        .onSubmit(commitPort)
                        .accessibilityIdentifier("mcp.port")
                }
            }

            tokenSection
            clientSection

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(EditorButtonStyle(prominent: true))
            }
        }
        .padding(18)
        .frame(width: 560)
        .background(ColorPalette.panelBackground)
        .onAppear { portText = String(service.configuration.port) }
    }

    private var tokenSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ACCESS TOKEN")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            HStack(spacing: 8) {
                Text(service.token)
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("mcp.token")
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(service.token, forType: .string)
                }
                .buttonStyle(EditorButtonStyle())
                Button("Regenerate") { service.regenerateToken() }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("mcp.regenerateToken")
            }
        }
    }

    private var clientSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("CLAUDE CODE")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Button("Copy") { copy(service.claudeCodeCommand) }
                    .buttonStyle(EditorButtonStyle())
            }
            Text(service.claudeCodeCommand)
                .font(Typography.mono())
                .foregroundStyle(ColorPalette.textPrimary)
                .textSelection(.enabled)
                .lineLimit(3)
                .accessibilityIdentifier("mcp.claudeCommand")

            HStack {
                Text("OTHER MCP CLIENTS")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Button("Copy") { copy(service.jsonConfiguration) }
                    .buttonStyle(EditorButtonStyle())
            }
            Text(service.jsonConfiguration)
                .font(Typography.mono())
                .foregroundStyle(ColorPalette.textPrimary)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ColorPalette.surfaceBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
                .accessibilityIdentifier("mcp.jsonConfiguration")
        }
    }

    private var statusColor: Color {
        switch service.status {
        case .stopped: return ColorPalette.textSecondary
        case .running: return ColorPalette.accent
        case .failed: return ColorPalette.playhead
        }
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { service.configuration.isEnabled },
            set: { service.setEnabled($0) }
        )
    }

    private func commitPort() {
        if let port = UInt16(portText), port >= 1024 {
            service.setPort(port)
        } else {
            portText = String(service.configuration.port)
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
