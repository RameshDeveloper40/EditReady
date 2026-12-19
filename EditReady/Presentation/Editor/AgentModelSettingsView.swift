import SwiftUI

struct AgentModelSettingsView: View {
    @Bindable var viewModel: AgentChatViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MODEL INTERPRETATION")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Text("Optional. Connect an OpenAI-compatible chat endpoint and the agent will interpret prompts with it. The offline parser stays as a fallback, and the API key is stored in the macOS Keychain.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)

            field("ENDPOINT URL", placeholder: "https://api.example.com/v1/chat/completions", text: endpointBinding)
                .accessibilityIdentifier("agent.endpoint")
            field("MODEL", placeholder: "model-name", text: modelBinding)
                .accessibilityIdentifier("agent.model")
            VStack(alignment: .leading, spacing: 4) {
                Text("API KEY")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                SecureField("API key", text: apiKeyBinding)
                    .textFieldStyle(.plain)
                    .font(Typography.body())
                    .padding(8)
                    .background(ColorPalette.surfaceBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
                    .accessibilityIdentifier("agent.apiKey")
            }

            if let error = viewModel.modelSettingsError {
                Text(error)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(EditorButtonStyle())
                Button("Save") { viewModel.saveModelSettings() }
                    .buttonStyle(EditorButtonStyle(prominent: true))
                    .accessibilityIdentifier("agent.saveModelSettings")
            }
        }
        .padding(18)
        .frame(width: 460)
        .background(ColorPalette.panelBackground)
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(Typography.body())
                .padding(8)
                .background(ColorPalette.surfaceBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
        }
    }

    private var endpointBinding: Binding<String> {
        Binding(
            get: { viewModel.modelConfiguration.endpointURL ?? "" },
            set: { viewModel.modelConfiguration.endpointURL = $0 }
        )
    }

    private var modelBinding: Binding<String> {
        Binding(
            get: { viewModel.modelConfiguration.modelName ?? "" },
            set: { viewModel.modelConfiguration.modelName = $0 }
        )
    }

    private var apiKeyBinding: Binding<String> {
        Binding(
            get: { viewModel.modelConfiguration.apiKey ?? "" },
            set: { viewModel.modelConfiguration.apiKey = $0 }
        )
    }
}
