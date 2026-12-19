import SwiftUI

struct AgentChatPanelView: View {
    @Bindable var viewModel: AgentChatViewModel

    private let suggestions = [
        "Remove filler words",
        "Split at playhead",
        "Captions on",
        "Undo"
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(ColorPalette.border)
            messageList
            if let plan = viewModel.pendingPlan {
                proposal(plan)
            }
            if viewModel.messages.count <= 1 {
                suggestionRow
            }
            composer
        }
        .background(ColorPalette.sidebarBackground)
        .sheet(isPresented: $viewModel.isShowingModelSettings) {
            AgentModelSettingsView(viewModel: viewModel)
        }
    }

    private var header: some View {
        HStack {
            Text("AGENT")
                .font(Typography.sectionHeader())
                .tracking(0.8)
                .foregroundStyle(ColorPalette.textSecondary)
            Spacer()
            Menu {
                Toggle("Auto-apply edits", isOn: $viewModel.settings.autoApplyEdits)
                Toggle("Detailed replies", isOn: $viewModel.settings.detailedReplies)
                Divider()
                Button("Model Settings…") { viewModel.isShowingModelSettings = true }
            } label: {
                Image(systemName: "gearshape")
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Agent settings")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.messages) { message in
                        messageBubble(message)
                            .id(message.id)
                    }
                }
                .padding(10)
            }
            .onChange(of: viewModel.messages.count) { _, _ in
                if let lastID = viewModel.messages.last?.id {
                    proxy.scrollTo(lastID, anchor: .bottom)
                }
            }
        }
    }

    private func messageBubble(_ message: AgentMessage) -> some View {
        Text(message.text)
            .font(Typography.body())
            .foregroundStyle(foregroundColor(for: message.role))
            .padding(8)
            .background(backgroundColor(for: message.role))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(accessibilityRole(for: message.role)): \(message.text)")
    }

    private func accessibilityRole(for role: AgentMessage.Role) -> String {
        switch role {
        case .user: return "You"
        case .assistant: return "Agent"
        case .error: return "Error"
        }
    }

    private func proposal(_ plan: AgentPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.summary)
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textPrimary)
            HStack(spacing: 8) {
                Button("Apply") {
                    Task { await viewModel.applyPendingPlan() }
                }
                .buttonStyle(EditorButtonStyle(prominent: true))
                Button("Discard") {
                    viewModel.discardPendingPlan()
                }
                .buttonStyle(EditorButtonStyle())
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ColorPalette.surfaceRaised)
    }

    private var suggestionRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button(suggestion) {
                        Task { await viewModel.send(suggestion) }
                    }
                    .buttonStyle(EditorButtonStyle())
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
        .scrollIndicators(.hidden)
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("Ask the agent to edit…", text: $viewModel.prompt)
                .textFieldStyle(.plain)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .accessibilityLabel("Message to the agent")
                .onSubmit {
                    Task { await viewModel.send() }
                }
            Button("Send", systemImage: "arrow.up.circle.fill") {
                Task { await viewModel.send() }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(ColorPalette.accent)
            .disabled(viewModel.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Send message")
        }
        .padding(8)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
        .padding(10)
    }

    private func foregroundColor(for role: AgentMessage.Role) -> Color {
        switch role {
        case .user: return ColorPalette.onAccent
        case .assistant: return ColorPalette.textPrimary
        case .error: return ColorPalette.playhead
        }
    }

    private func backgroundColor(for role: AgentMessage.Role) -> Color {
        switch role {
        case .user: return ColorPalette.accent
        case .assistant: return ColorPalette.surfaceRaised
        case .error: return ColorPalette.surfaceBackground
        }
    }
}
