import SwiftUI

struct AgentChatPanelView: View {
    @Bindable var viewModel: AgentChatViewModel
    let onAttachSelection: () -> Void
    let mentionCandidates: () -> [AgentMention]

    @State private var mentionQuery: String?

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
            referenceRow
            linkRow
            queueRow
            if let mentionQuery {
                mentionList(mentionQuery)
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
            Button("Attach selection", systemImage: "paperclip") { onAttachSelection() }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(ColorPalette.textSecondary)
                .help("Attach the current selection to the next request")
                .accessibilityIdentifier("agent.attachSelection")
            Menu {
                Toggle("Auto-apply edits", isOn: $viewModel.settings.autoApplyEdits)
                Toggle("Detailed replies", isOn: $viewModel.settings.detailedReplies)
                Divider()
                Button("Model Settings…") { viewModel.isShowingModelSettings = true }
                    .accessibilityIdentifier("agent.modelSettings")
            } label: {
                Image(systemName: "gearshape")
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            .accessibilityIdentifier("agent.settingsMenu")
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

    @ViewBuilder
    private var referenceRow: some View {
        if !viewModel.attachedReferences.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(viewModel.attachedReferences) { reference in
                        HStack(spacing: 4) {
                            Text(reference.label)
                                .font(Typography.caption())
                                .foregroundStyle(ColorPalette.textPrimary)
                                .lineLimit(1)
                            Button {
                                viewModel.removeReference(id: reference.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(ColorPalette.textSecondary)
                            .accessibilityLabel("Remove reference")
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ColorPalette.surfaceRaised)
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 10)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("agent.references")
        }
    }

    @ViewBuilder
    private var linkRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "link")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(ColorPalette.textSecondary)
                    .accessibilityHidden(true)
                TextField("Paste a product or website link", text: $viewModel.linkDraft)
                    .textFieldStyle(.plain)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .onSubmit { Task { await viewModel.ingestLink() } }
                    .accessibilityIdentifier("agent.linkField")
                if viewModel.isIngestingLink {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Button("Add Link", systemImage: "plus.circle") {
                        Task { await viewModel.ingestLink() }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(ColorPalette.textSecondary)
                    .disabled(viewModel.linkDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("agent.ingestLink")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(ColorPalette.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            if let linkError = viewModel.linkError {
                Text(linkError)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
                    .accessibilityIdentifier("agent.linkError")
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private var queueRow: some View {
        if !viewModel.queuedPrompts.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(viewModel.queuedPrompts) { queued in
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(ColorPalette.textSecondary)
                            .accessibilityHidden(true)
                        Text(queued.text)
                            .font(Typography.caption())
                            .foregroundStyle(ColorPalette.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Button {
                            viewModel.removeQueuedPrompt(id: queued.id)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .bold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(ColorPalette.textSecondary)
                        .accessibilityLabel("Remove queued prompt")
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ColorPalette.surfaceRaised)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 10)
            .accessibilityIdentifier("agent.queue")
        }
    }

    @ViewBuilder
    private func mentionList(_ query: String) -> some View {
        let matches = Array(
            mentionCandidates()
                .filter { $0.label.localizedCaseInsensitiveContains(query) }
                .prefix(6)
        )
        if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(matches) { mention in
                    Button {
                        insert(mention)
                    } label: {
                        HStack {
                            Text(mention.label)
                                .font(Typography.body())
                                .foregroundStyle(ColorPalette.textPrimary)
                            Spacer()
                            Text(mention.kind.rawValue)
                                .font(Typography.caption())
                                .foregroundStyle(ColorPalette.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(ColorPalette.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 10)
            .accessibilityIdentifier("agent.mentionList")
        }
    }

    private func updateMentionQuery() {
        let text = viewModel.prompt
        guard let atIndex = text.lastIndex(of: "@") else {
            mentionQuery = nil
            return
        }
        let query = text[text.index(after: atIndex)...]
        guard !query.isEmpty, !query.contains(where: \.isWhitespace) else {
            mentionQuery = nil
            return
        }
        mentionQuery = String(query)
    }

    private func insert(_ mention: AgentMention) {
        guard let atIndex = viewModel.prompt.lastIndex(of: "@") else { return }
        viewModel.prompt = String(viewModel.prompt[..<atIndex]) + "@\(mention.label) "
        viewModel.attachReferences([mention.reference])
        mentionQuery = nil
    }

    private func sendPrompt() {
        let candidates = mentionCandidates()
        let prompt = viewModel.prompt
        mentionQuery = nil
        Task { await viewModel.sendWithMentions(prompt, candidates: candidates) }
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("Ask the agent to edit…", text: $viewModel.prompt)
                .textFieldStyle(.plain)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .accessibilityLabel("Message to the agent")
                .onChange(of: viewModel.prompt) { _, _ in
                    updateMentionQuery()
                }
                .onSubmit {
                    sendPrompt()
                }
            if viewModel.isRunning {
                Button("Stop", systemImage: "stop.circle.fill") {
                    viewModel.stop()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(ColorPalette.playhead)
                .help("Stop the running request")
                .accessibilityLabel("Stop the running request")
                .accessibilityIdentifier("agent.stop")
            }
            Button("Send", systemImage: "arrow.up.circle.fill") {
                sendPrompt()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(ColorPalette.accent)
            .disabled(viewModel.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .help(viewModel.isRunning ? "Queue this prompt" : "Send message")
            .accessibilityLabel("Send message")
            .accessibilityIdentifier("agent.send")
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
