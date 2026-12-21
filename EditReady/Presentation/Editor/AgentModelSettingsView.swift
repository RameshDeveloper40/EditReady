import SwiftUI

struct AgentModelSettingsView: View {
    @Bindable var viewModel: AgentChatViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = AgentModelConfiguration.empty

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
                Text(
                    draft.requiresAPIKey
                        ? "Required for remote endpoints."
                        : "Optional for a local endpoint such as localhost."
                )
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
            }

            temperatureSection
            autoAllowSection
            memorySection

            if let error = viewModel.modelSettingsError {
                Text(error)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
            }

            if let result = viewModel.modelConnectionResult {
                switch result {
                case .success(let message):
                    Text(message)
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textPrimary)
                        .accessibilityIdentifier("agent.modelConnectionSuccess")
                case .failure(let message):
                    Text(message)
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.playhead)
                        .accessibilityIdentifier("agent.modelConnectionFailure")
                }
            }

            HStack {
                Button(viewModel.isTestingModelConnection ? "Testing" : "Test Connection") {
                    Task { await viewModel.testModelConnection(configuration: draft) }
                }
                .buttonStyle(EditorButtonStyle())
                .disabled(viewModel.isTestingModelConnection)
                .accessibilityIdentifier("agent.testModelConnection")
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("agent.cancelModelSettings")
                Button("Save") {
                    viewModel.modelConfiguration = draft
                    viewModel.saveModelSettings()
                }
                    .buttonStyle(EditorButtonStyle(prominent: true))
                    .accessibilityIdentifier("agent.saveModelSettings")
            }
        }
        .padding(18)
        .frame(width: 460)
        .background(ColorPalette.panelBackground)
        .onAppear { draft = viewModel.modelConfiguration }
    }

    private var temperatureSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("TEMPERATURE")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Text(String(format: "%.1f", draft.normalizedTemperature))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
            Slider(value: $draft.temperature, in: 0...2, step: 0.1)
                .tint(ColorPalette.accent)
                .accessibilityIdentifier("agent.temperature")
        }
    }

    private var autoAllowSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("AUTO-ALLOW")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            ForEach(AgentActionCategory.allCases) { category in
                Toggle(
                    category.title,
                    isOn: Binding(
                        get: { viewModel.isCategoryAutoAllowed(category) },
                        set: { viewModel.setCategoryAutoAllowed($0, for: category) }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityIdentifier("agent.autoAllow.\(category.rawValue)")
            }
        }
    }

    private var memorySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("MEMORY")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Button("Clear Memory") { viewModel.clearMemory() }
                    .buttonStyle(EditorButtonStyle())
                    .disabled(viewModel.memory.entries.isEmpty)
                    .accessibilityIdentifier("agent.clearMemory")
            }
            if viewModel.memory.entries.isEmpty {
                Text("No remembered requests.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            } else {
                ForEach(viewModel.memory.entries.prefix(5)) { entry in
                    Text(entry.prompt)
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textPrimary)
                        .lineLimit(1)
                }
            }
            if let memoryError = viewModel.memoryError {
                Text(memoryError)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
            }
        }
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
            get: { draft.endpointURL ?? "" },
            set: { draft.endpointURL = $0 }
        )
    }

    private var modelBinding: Binding<String> {
        Binding(
            get: { draft.modelName ?? "" },
            set: { draft.modelName = $0 }
        )
    }

    private var apiKeyBinding: Binding<String> {
        Binding(
            get: { draft.apiKey ?? "" },
            set: { draft.apiKey = $0 }
        )
    }
}
