import SwiftUI

struct GenerationPanelView: View {
    let viewModel: EditorViewModel
    @Bindable private var generation: GenerationPanelState
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GenerationConfiguration?

    init(viewModel: EditorViewModel) {
        self.viewModel = viewModel
        _generation = Bindable(wrappedValue: viewModel.generation)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if generation.isShowingSettings {
                settings
            } else {
                generator
            }
        }
        .padding(18)
        .frame(width: 460)
        .background(ColorPalette.panelBackground)
        .task { await viewModel.prepareGeneration() }
    }

    private var header: some View {
        HStack {
            Label("Generate Media", systemImage: "sparkles")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button(
                generation.isShowingSettings ? "Back" : "Settings",
                systemImage: generation.isShowingSettings ? "chevron.left" : "gearshape"
            ) {
                toggleSettings()
            }
            .buttonStyle(EditorButtonStyle())
            .accessibilityIdentifier("generation.settings")
            Button("Done") { dismiss() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("generation.done")
        }
    }

    private var generator: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Type", selection: capabilityBinding) {
                ForEach(GenerationCapability.allCases, id: \.self) { capability in
                    Text(capability.rawValue.capitalized).tag(capability)
                }
            }
            .pickerStyle(.segmented)
            .disabled(generation.phase.isRunning)
            .accessibilityIdentifier("generation.capability")

            TextEditor(text: $generation.prompt)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 90)
                .background(ColorPalette.surfaceBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
                .disabled(generation.phase.isRunning)
                .accessibilityLabel("Generation prompt")
                .accessibilityIdentifier("generation.prompt")

            if generation.capability == .speech {
                labeledField("VOICE", placeholder: "Voice name or ID", text: $generation.voiceIdentifier)
                    .disabled(generation.phase.isRunning)
                    .accessibilityIdentifier("generation.voice")
            }

            if !viewModel.hasGenerationProvider {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "key")
                        .foregroundStyle(ColorPalette.textSecondary)
                    Text("Connect your generation agent to enable \(generation.capability.rawValue) generation.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                    Button("Open Settings") {
                        generation.isShowingSettings = true
                    }
                    .buttonStyle(EditorButtonStyle())
                }
            }

            if let request = generation.pendingApproval {
                approvalCard(request)
            } else {
                HStack(spacing: 10) {
                    if generation.phase.isRunning {
                        ProgressView()
                            .controlSize(.small)
                        Text("Generating \(generation.capability.rawValue)…")
                            .font(Typography.body())
                            .foregroundStyle(ColorPalette.textSecondary)
                        Spacer()
                        Button("Cancel", systemImage: "xmark") { viewModel.cancelGeneration() }
                            .buttonStyle(EditorButtonStyle())
                            .accessibilityIdentifier("generation.cancel")
                    } else {
                        Button("Generate") { viewModel.startGeneration() }
                            .buttonStyle(EditorButtonStyle(prominent: true))
                            .disabled(!viewModel.canStartGeneration)
                            .accessibilityIdentifier("generation.start")
                        Spacer()
                    }
                }
            }

            phaseMessage

            if let errorMessage = generation.errorMessage {
                Text(errorMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
                    .accessibilityIdentifier("generation.error")
            }
        }
    }

    private func approvalCard(_ request: GenerationApprovalRequest) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Approve \(request.capability.rawValue) generation", systemImage: "checkmark.shield")
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
            if let providerName = request.providerName {
                Text("Provider: \(providerName)")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            Text("\"\(request.prompt)\"")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
                .lineLimit(3)
            HStack(spacing: 8) {
                Button("Cancel") { viewModel.cancelPendingGeneration() }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("generation.approval.cancel")
                Spacer()
                Button("Allow Once") {
                    Task { await viewModel.approvePendingGeneration(allowAlways: false) }
                }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("generation.approval.once")
                Button("Always Allow \(request.capability.rawValue.capitalized)") {
                    Task { await viewModel.approvePendingGeneration(allowAlways: true) }
                }
                .buttonStyle(EditorButtonStyle(prominent: true))
                .accessibilityIdentifier("generation.approval.always")
            }
        }
        .padding(10)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
        .accessibilityIdentifier("generation.approvalCard")
    }

    @ViewBuilder
    private var phaseMessage: some View {
        switch generation.phase {
        case .finished(let name):
            Label("Added \(name) to the media pool and timeline.", systemImage: "checkmark.circle")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.accent)
        case .cancelled:
            Label("Generation cancelled.", systemImage: "xmark.circle")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.playhead)
        case .idle, .running:
            EmptyView()
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Point EditReady at your own generation agent. The API key is stored in the macOS Keychain and never leaves this Mac.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)

            labeledField("AGENT NAME", placeholder: "My Generation Agent", text: serviceNameBinding)
                .accessibilityIdentifier("generation.serviceName")
            labeledField("ENDPOINT URL", placeholder: "https://your-agent.example.com/generate", text: endpointBinding)
                .accessibilityIdentifier("generation.endpoint")

            VStack(alignment: .leading, spacing: 4) {
                Text("API KEY")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                SecureField("API key (sent as a Bearer token)", text: apiKeyBinding)
                    .textFieldStyle(.plain)
                    .font(Typography.body())
                    .padding(8)
                    .background(ColorPalette.surfaceBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
                    .accessibilityIdentifier("generation.apiKey")
            }

            ForEach(GenerationCapability.allCases, id: \.self) { capability in
                labeledField(
                    "\(capability.rawValue.uppercased()) MODEL (OPTIONAL)",
                    placeholder: "Model name passed to your agent",
                    text: modelBinding(for: capability)
                )
                .accessibilityIdentifier("generation.model.\(capability.rawValue)")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("AUTO-ALLOW GENERATION")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                ForEach(GenerationCapability.allCases, id: \.self) { capability in
                    Toggle(isOn: autoAllowBinding(for: capability)) {
                        Text("\(capability.rawValue.capitalized) without asking")
                            .font(Typography.body())
                            .foregroundStyle(ColorPalette.textPrimary)
                    }
                    .toggleStyle(.checkbox)
                    .accessibilityIdentifier("generation.autoAllow.\(capability.rawValue)")
                }
            }

            if let errorMessage = generation.errorMessage {
                Text(errorMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
            }

            HStack {
                Spacer()
                Button("Cancel") { cancelSettings() }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("generation.cancelSettings")
                Button("Save") { saveSettings() }
                .buttonStyle(EditorButtonStyle(prominent: true))
                .accessibilityIdentifier("generation.saveSettings")
            }
        }
    }

    private var capabilityBinding: Binding<GenerationCapability> {
        Binding(
            get: { generation.capability },
            set: { viewModel.selectGenerationCapability($0) }
        )
    }

    private var apiKeyBinding: Binding<String> {
        Binding(
            get: { settingsDraft.apiKey ?? "" },
            set: { settingsDraft.apiKey = $0 }
        )
    }

    private var serviceNameBinding: Binding<String> {
        Binding(
            get: { settingsDraft.serviceName ?? "" },
            set: { settingsDraft.serviceName = $0 }
        )
    }

    private var endpointBinding: Binding<String> {
        Binding(
            get: { settingsDraft.baseURL ?? "" },
            set: { settingsDraft.baseURL = $0 }
        )
    }

    private var settingsDraft: GenerationConfiguration {
        get { draft ?? generation.configuration }
        nonmutating set { draft = newValue }
    }

    private func toggleSettings() {
        if generation.isShowingSettings {
            draft = nil
        } else {
            draft = generation.configuration
        }
        generation.isShowingSettings.toggle()
        generation.errorMessage = nil
    }

    private func cancelSettings() {
        draft = nil
        generation.isShowingSettings = false
        generation.errorMessage = nil
    }

    private func saveSettings() {
        if let draft {
            generation.configuration = draft
        }
        draft = nil
        Task { await viewModel.saveGenerationSettings() }
    }

    private func labeledField(_ title: String, placeholder: String, text: Binding<String>) -> some View {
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

    private func autoAllowBinding(for capability: GenerationCapability) -> Binding<Bool> {
        Binding(
            get: { viewModel.isGenerationAutoAllowed(capability) },
            set: { allowed in
                viewModel.applyGenerationAutoAllow(allowed, for: capability)
                Task { await viewModel.saveGenerationApproval() }
            }
        )
    }

    private func modelBinding(for capability: GenerationCapability) -> Binding<String> {
        Binding(
            get: { settingsDraft.modelIDs[capability] ?? "" },
            set: { settingsDraft.modelIDs[capability] = $0 }
        )
    }
}
