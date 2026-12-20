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

            temperatureSection
            autoAllowSection
            memorySection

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

    private var temperatureSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("TEMPERATURE")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Text(String(format: "%.1f", viewModel.modelConfiguration.normalizedTemperature))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
            Slider(value: $viewModel.modelConfiguration.temperature, in: 0...2, step: 0.1)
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
