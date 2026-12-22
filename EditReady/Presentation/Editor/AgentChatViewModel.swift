import Foundation
import Observation
import OSLog

@MainActor
protocol AgentEditorActions {
    func removeFillerWordsFromTranscript() async -> AgentActionOutcome
    func splitAtPlayhead() async -> AgentActionOutcome
    func deleteSelectedClip() async -> AgentActionOutcome
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome
    func undo() async -> AgentActionOutcome
    func redo() async -> AgentActionOutcome
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome
    func transcribeSelectedAsset() async -> AgentActionOutcome
    func seekPlayhead(seconds: Double) -> AgentActionOutcome
    func splitAt(seconds: Double) async -> AgentActionOutcome
    func addTitle(text: String) async -> AgentActionOutcome
    func selectClip(at index: Int) -> AgentActionOutcome
    func addClip(named name: String) async -> AgentActionOutcome
    func addAudio(named name: String) async -> AgentActionOutcome
    func setTitleText(text: String) async -> AgentActionOutcome
    func setTitleColor(named color: TitleColor) async -> AgentActionOutcome
    func setTitleStyle(style: MotionGraphicsStyle) async -> AgentActionOutcome
    func setClipExposure(value: Double) async -> AgentActionOutcome
    func setClipContrast(value: Double) async -> AgentActionOutcome
    func setClipSaturation(value: Double) async -> AgentActionOutcome
    func setClipTemperature(value: Double) async -> AgentActionOutcome
    func resetClipColor() async -> AgentActionOutcome
    func markIn() async -> AgentActionOutcome
    func markOut() async -> AgentActionOutcome
    func clearRange() async -> AgentActionOutcome
    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome
    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome
    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome
    func createAudioTrack() async -> AgentActionOutcome
    func deleteAudioTrack(index: Int) async -> AgentActionOutcome
    func detectScenes() async -> AgentActionOutcome
    func matchColorToClip(index: Int) async -> AgentActionOutcome
    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome
    func selectMedia(at index: Int) -> AgentActionOutcome
    func removeMedia(named name: String) async -> AgentActionOutcome
    func deleteWordMatching(text: String) async -> AgentActionOutcome
    func importMedia(from urls: [URL]) async -> [MediaAsset]
    func timelineDescription() -> String
    func mediaDescription() -> String
    func transcriptDescription() -> String
}

private struct AgentCommandReport {
    var performedCommands: [AgentCommand] = []
    var skippedReasons: [String] = []
    var answers: [String] = []

    var didPerformAnything: Bool { !performedCommands.isEmpty }
}

struct AgentSettings: Equatable {
    var autoApplyEdits = true
    var detailedReplies = false
    var autoAllowCategories: Set<AgentActionCategory> = Set(AgentActionCategory.allCases)
}

enum AgentModelConnectionResult: Equatable {
    case success(String)
    case failure(String)
}

struct QueuedAgentPrompt: Identifiable, Equatable, Sendable {
    let id: UUID
    let text: String

    init(id: UUID = UUID(), text: String) {
        self.id = id
        self.text = text
    }
}

nonisolated struct AgentMessage: Identifiable, Equatable, Codable, Sendable {
    nonisolated enum Role: String, Codable, Sendable {
        case user
        case assistant
        case error
    }

    let id: UUID
    let role: Role
    let text: String

    init(id: UUID = UUID(), role: Role, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}

@MainActor
@Observable
final class AgentChatViewModel {
    private static let autoApplyKey = "agent.autoApplyEdits"
    private static let detailedRepliesKey = "agent.detailedReplies"
    private static let autoAllowCategoriesKey = "agent.autoAllowCategories"
    private static let maximumReferenceCount = 8
    private static let maximumConversationCount = 50
    static let welcomeMessage = AgentMessage(
        role: .assistant,
        text: "Tell me what to change in the edit. I can inspect the timeline, media or transcript, remove filler words, split, trim, move clips, toggle captions, transcribe and undo."
    )

    private(set) var messages: [AgentMessage]
    private(set) var conversations: [AgentConversation] = []
    private(set) var currentConversationID = UUID()
    private(set) var conversationError: String?
    private(set) var pendingPlan: AgentPlan?
    private(set) var memory = AgentMemory()
    private(set) var memoryError: String?
    private(set) var isRunning = false
    private(set) var queuedPrompts: [QueuedAgentPrompt] = []
    var prompt = ""
    var attachedReferences: [AgentReference] = []
    var linkDraft = ""
    private(set) var isIngestingLink = false
    private(set) var linkError: String?
    var modelConfiguration = AgentModelConfiguration.empty
    var isShowingModelSettings = false
    var modelSettingsError: String?
    private(set) var modelConnectionResult: AgentModelConnectionResult?
    private(set) var isTestingModelConnection = false
    var settings: AgentSettings {
        didSet { saveSettings() }
    }

    private let logger = Logger(subsystem: "EditReady", category: "AgentChat")
    private let editor: any AgentEditorActions
    private let memoryStore: any AgentMemoryStore
    private let defaults: UserDefaults
    private let modelConfigurationStore: any AgentModelConfigurationStore
    private let conversationStore: (any AgentConversationStore)?
    private let interpreterFactory: any AgentCommandInterpreterFactory
    private let linkFetcher: any WebPageLinkFetcher
    private var modelInterpreter: (any AgentCommandInterpreting)?
    private var isStopRequested = false
    private var runningRequestTask: Task<Void, Never>?

    init(
        editor: any AgentEditorActions,
        memoryStore: any AgentMemoryStore,
        defaults: UserDefaults = .standard,
        modelConfigurationStore: any AgentModelConfigurationStore,
        interpreterFactory: any AgentCommandInterpreterFactory,
        linkFetcher: any WebPageLinkFetcher = UnavailableWebPageLinkFetcher(),
        conversationStore: (any AgentConversationStore)? = nil
    ) {
        self.editor = editor
        self.memoryStore = memoryStore
        self.defaults = defaults
        self.modelConfigurationStore = modelConfigurationStore
        self.interpreterFactory = interpreterFactory
        self.linkFetcher = linkFetcher
        self.conversationStore = conversationStore
        settings = AgentSettings(
            autoApplyEdits: defaults.object(forKey: Self.autoApplyKey) as? Bool ?? true,
            detailedReplies: defaults.object(forKey: Self.detailedRepliesKey) as? Bool ?? false,
            autoAllowCategories: Self.loadAutoAllowCategories(from: defaults)
        )
        let storedConversations = (try? conversationStore?.load()) ?? nil ?? []
        conversations = storedConversations
        messages = storedConversations.first?.messages ?? [Self.welcomeMessage]
        if let firstConversation = storedConversations.first {
            currentConversationID = firstConversation.id
        } else {
            let conversation = AgentConversation(messages: messages)
            conversations = [conversation]
            currentConversationID = conversation.id
        }
        modelConfiguration = (try? modelConfigurationStore.load()) ?? .empty
        modelInterpreter = interpreterFactory.makeInterpreter(configuration: modelConfiguration)
        do {
            memory = try memoryStore.load()
        } catch {
            memoryError = error.localizedDescription
        }
    }

    func send() async {
        await send(prompt)
    }

    func send(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        prompt = ""
        queuedPrompts.append(QueuedAgentPrompt(text: trimmed))
        await drainQueue()
    }

    func stop() {
        guard isRunning else { return }
        isStopRequested = true
        queuedPrompts.removeAll()
        runningRequestTask?.cancel()
    }

    func removeQueuedPrompt(id: UUID) {
        queuedPrompts.removeAll { $0.id == id }
    }

    private func drainQueue() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        while let next = queuedPrompts.first {
            queuedPrompts.removeFirst()
            isStopRequested = false
            let requestTask = Task { await self.run(next.text) }
            runningRequestTask = requestTask
            await requestTask.value
            runningRequestTask = nil
        }
    }

    private static let maximumAgentRounds = 5

    private func run(_ trimmed: String) async {
        defer {
            archiveCurrentConversation()
            persistConversations()
        }
        messages.append(AgentMessage(role: .user, text: trimmed))
        let references = attachedReferences
        attachedReferences.removeAll()
        var roundPrompt = trimmed
        var isFirstRound = true
        for round in 0..<Self.maximumAgentRounds {
            do {
                let plan = try await interpret(roundPrompt, references: isFirstRound ? references : [])
                if isFirstRound {
                    recordMemory(prompt: trimmed, summary: plan.reply ?? plan.summary)
                }
                isFirstRound = false
                guard !isStopRequested else {
                    messages.append(
                        AgentMessage(role: .assistant, text: "Stopped before applying: \(plan.summary)")
                    )
                    return
                }
                guard !plan.commands.isEmpty else {
                    if let reply = plan.reply {
                        messages.append(AgentMessage(role: .assistant, text: reply))
                    }
                    return
                }
                let report = await handle(plan)
                guard canContinueAfter(plan, report: report, round: round) else { return }
                roundPrompt = followUpPrompt(original: trimmed, report: report)
            } catch {
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                if error is UnsupportedAgentRequest || isUnknownCommand(error) {
                    messages.append(AgentMessage(role: .assistant, text: AgentCapabilities.reply))
                } else {
                    messages.append(AgentMessage(role: .error, text: error.localizedDescription))
                }
                return
            }
        }
    }

    private func canContinueAfter(_ plan: AgentPlan, report: AgentCommandReport, round: Int) -> Bool {
        guard modelInterpreter != nil,
              settings.autoApplyEdits,
              round < Self.maximumAgentRounds - 1,
              !isStopRequested else { return false }
        guard !report.answers.isEmpty || !report.skippedReasons.isEmpty else { return false }
        let isInspectionOnly = plan.commands.allSatisfy { $0.category == .inspection }
        let nothingPerformed = report.performedCommands.isEmpty
        return isInspectionOnly || nothingPerformed
    }

    private func followUpPrompt(original: String, report: AgentCommandReport) -> String {
        let results = (report.answers + report.skippedReasons).joined(separator: "\n")
        return """
        \(original)

        Tool results from the previous round:
        \(results)

        Continue the request using these results. Do not repeat inspections or commands that already ran. \
        If a command was skipped, address the reason (for example transcribe first) or stop and explain.
        """
    }

    private func isUnknownCommand(_ error: Error) -> Bool {
        guard let planError = error as? InvalidAgentPlanError,
              case .unknownCommand = planError else { return false }
        return true
    }

    func newChat() {
        archiveCurrentConversation()
        let conversation = AgentConversation(messages: [Self.welcomeMessage])
        conversations.insert(conversation, at: 0)
        currentConversationID = conversation.id
        messages = conversation.messages
        persistConversations()
    }

    func selectConversation(id: UUID) {
        guard id != currentConversationID,
              let conversation = conversations.first(where: { $0.id == id }) else { return }
        archiveCurrentConversation()
        currentConversationID = id
        messages = conversation.messages
        if let index = conversations.firstIndex(where: { $0.id == id }) {
            let selected = conversations.remove(at: index)
            conversations.insert(selected, at: 0)
        }
        persistConversations()
    }

    private func archiveCurrentConversation() {
        guard let index = conversations.firstIndex(where: { $0.id == currentConversationID }) else { return }
        conversations[index].messages = messages
        conversations[index].updatedAt = .now
        if let firstUserMessage = messages.first(where: { $0.role == .user }) {
            let trimmed = firstUserMessage.text.trimmingCharacters(in: .whitespacesAndNewlines)
            conversations[index].title = String(trimmed.prefix(40))
        }
    }

    private func persistConversations() {
        guard let conversationStore else { return }
        do {
            try conversationStore.save(Array(conversations.prefix(Self.maximumConversationCount)))
            conversationError = nil
        } catch {
            conversationError = error.localizedDescription
        }
    }

    func clearMemory() {
        memory.clear()
        do {
            try memoryStore.save(memory)
            memoryError = nil
        } catch {
            memoryError = error.localizedDescription
        }
    }

    func isCategoryAutoAllowed(_ category: AgentActionCategory) -> Bool {
        settings.autoAllowCategories.contains(category)
    }

    func setCategoryAutoAllowed(_ allowed: Bool, for category: AgentActionCategory) {
        if allowed {
            settings.autoAllowCategories.insert(category)
        } else {
            settings.autoAllowCategories.remove(category)
        }
    }

    func saveModelSettings() {
        do {
            try modelConfigurationStore.save(modelConfiguration)
            modelInterpreter = interpreterFactory.makeInterpreter(configuration: modelConfiguration)
            modelSettingsError = nil
            modelConnectionResult = nil
            isShowingModelSettings = false
        } catch {
            modelSettingsError = error.localizedDescription
        }
    }

    func testModelConnection(configuration: AgentModelConfiguration) async {
        guard !isTestingModelConnection else { return }
        guard let interpreter = interpreterFactory.makeInterpreter(configuration: configuration) else {
            modelConnectionResult = .failure("Set an endpoint URL, a model and an API key first.")
            return
        }
        isTestingModelConnection = true
        modelConnectionResult = nil
        defer { isTestingModelConnection = false }
        do {
            let plan = try await interpreter.interpret(prompt: "undo")
            modelConnectionResult = .success("Connected. The model replied: \(plan.summary)")
        } catch {
            modelConnectionResult = .failure(error.localizedDescription)
        }
    }

    func applyPendingPlan() async {
        guard let plan = pendingPlan else { return }
        pendingPlan = nil
        let report = await execute(plan.commands)
        appendReply(for: plan, report: report)
    }

    func discardPendingPlan() {
        guard let plan = pendingPlan else { return }
        pendingPlan = nil
        messages.append(AgentMessage(role: .assistant, text: "Discarded. \(plan.summary)"))
    }

    func sendWithMentions(_ text: String, candidates: [AgentMention]) async {
        let resolved: String
        do {
            resolved = try resolveMentions(in: text, candidates: candidates)
        } catch {
            messages.append(AgentMessage(role: .error, text: error.localizedDescription))
            return
        }
        await send(resolved)
    }

    func resolveMentions(in text: String, candidates: [AgentMention]) throws -> String {
        var resolved = text
        var matchedReferences: [AgentReference] = []
        for candidate in candidates.sorted(by: { $0.label.count > $1.label.count }) {
            let token = "@\(candidate.label)"
            while let range = resolved.range(of: token) {
                resolved.replaceSubrange(range, with: candidate.label)
                matchedReferences.append(candidate.reference)
            }
        }
        if let leftover = Self.firstUnresolvedMention(in: resolved) {
            throw AgentMentionError.unknownMention("@\(leftover)")
        }
        attachReferences(matchedReferences)
        return resolved
    }

    private static func firstUnresolvedMention(in text: String) -> String? {
        guard let atIndex = text.firstIndex(of: "@") else { return nil }
        let remainder = text[text.index(after: atIndex)...]
        let token = remainder.prefix { !$0.isWhitespace && $0 != "@" }
        return token.isEmpty ? nil : String(token)
    }

    func attachReferences(_ references: [AgentReference]) {
        for reference in references where !attachedReferences.contains(where: { $0.id == reference.id }) {
            guard attachedReferences.count < Self.maximumReferenceCount else { break }
            attachedReferences.append(reference)
        }
    }

    func removeReference(id: String) {
        attachedReferences.removeAll { $0.id == id }
    }

    func ingestLink() async {
        let trimmed = linkDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isIngestingLink, !trimmed.isEmpty else { return }
        guard let url = URL(string: trimmed), url.scheme != nil else {
            linkError = WebPageLinkError.invalidLink.errorDescription
            return
        }
        isIngestingLink = true
        linkError = nil
        defer { isIngestingLink = false }
        do {
            let page = try await linkFetcher.fetchPage(from: url)
            let importedAssets = await editor.importMedia(from: page.imageFiles)
            attachReferences([.link(url: page.content.url, title: page.content.title)])

            var parts = ["Fetched \"\(page.content.title)\" from \(page.content.url.host() ?? page.content.url.absoluteString)."]
            if !importedAssets.isEmpty {
                parts.append("Added \(importedAssets.count) image\(importedAssets.count == 1 ? "" : "s") to the media pool.")
            }
            if page.failedImageCount > 0 {
                parts.append("\(page.failedImageCount) image\(page.failedImageCount == 1 ? "" : "s") could not be downloaded.")
            }
            if !page.content.brandColors.isEmpty {
                parts.append("Brand colors: \(page.content.brandColors.joined(separator: ", ")).")
            }
            if !page.content.summary.isEmpty {
                parts.append("Copy: \(page.content.summary)")
            }
            messages.append(AgentMessage(role: .assistant, text: parts.joined(separator: " ")))
            linkDraft = ""
        } catch {
            linkError = error.localizedDescription
        }
    }

    private func interpret(_ prompt: String, references: [AgentReference]) async throws -> AgentPlan {
        guard let modelInterpreter else {
            return try InterpretAgentCommandUseCase().execute(prompt: prompt).naming(references)
        }
        do {
            let modelPrompt = promptWithContext(prompt, references: references)
            return try await modelInterpreter.interpret(prompt: modelPrompt).naming(references)
        } catch let error as InvalidAgentPlanError {
            throw error
        } catch let modelError {
            logger.error(
                "Model interpretation failed, falling back to the offline parser: \(modelError.localizedDescription, privacy: .public)"
            )
            do {
                return try InterpretAgentCommandUseCase().execute(prompt: prompt).naming(references)
            } catch {
                throw modelError
            }
        }
    }

    @discardableResult
    private func handle(_ plan: AgentPlan) async -> AgentCommandReport {
        guard settings.autoApplyEdits else {
            pendingPlan = plan
            let proposal = plan.reply.map { "\($0) \(plan.summary)" } ?? plan.summary
            messages.append(AgentMessage(role: .assistant, text: "\(proposal) Apply? Auto-apply edits is off."))
            return AgentCommandReport()
        }
        let allowedCommands = plan.commands.filter {
            $0.category == .inspection || settings.autoAllowCategories.contains($0.category)
        }
        let heldCommands = plan.commands.filter {
            $0.category != .inspection && !settings.autoAllowCategories.contains($0.category)
        }
        let allowedReport = await execute(allowedCommands)
        guard !isStopRequested else {
            messages.append(
                AgentMessage(
                    role: .assistant,
                    text: "Stopped. Completed changes stay on the timeline and are undoable."
                )
            )
            return allowedReport
        }
        guard !heldCommands.isEmpty else {
            appendReply(for: plan, report: allowedReport)
            return allowedReport
        }
        let heldPlan = AgentPlan(commands: heldCommands, summary: AgentCommandSummary.make(for: heldCommands))
        pendingPlan = heldPlan
        let allowedSummary = allowedReport.performedCommands.isEmpty
            ? ""
            : AgentCommandSummary.make(for: allowedReport.performedCommands) + " "
        messages.append(
            AgentMessage(role: .assistant, text: "\(allowedSummary)Waiting for approval: \(heldPlan.summary) Apply?")
        )
        return allowedReport
    }

    private func execute(_ commands: [AgentCommand]) async -> AgentCommandReport {
        var report = AgentCommandReport()
        for command in commands {
            guard !isStopRequested else { break }
            let outcome = await AgentCommandRunner.run(command, on: editor)
            switch outcome {
            case .performed:
                report.performedCommands.append(command)
            case .skipped(let reason):
                report.skippedReasons.append(reason)
            case .answered(let text):
                report.answers.append("\(command.toolName): \(text)")
            }
        }
        return report
    }

    private func appendReply(for plan: AgentPlan, report: AgentCommandReport) {
        if !report.answers.isEmpty {
            var parts = report.answers
            if !report.performedCommands.isEmpty {
                parts.insert(AgentCommandSummary.make(for: report.performedCommands), at: 0)
            }
            if !report.skippedReasons.isEmpty {
                parts.append("Not done: " + report.skippedReasons.joined(separator: " "))
            }
            messages.append(AgentMessage(role: .assistant, text: parts.joined(separator: "\n\n")))
            return
        }
        let summary: String
        if !report.didPerformAnything {
            let reasons = report.skippedReasons.joined(separator: " ")
            summary = reasons.isEmpty ? "Nothing changed." : "Nothing changed. \(reasons)"
        } else if report.skippedReasons.isEmpty {
            summary = plan.summary
        } else {
            summary = "\(AgentCommandSummary.make(for: report.performedCommands)) Not done: \(report.skippedReasons.joined(separator: " "))"
        }
        let reply: String
        if let modelReply = plan.reply {
            reply = report.skippedReasons.isEmpty
                ? modelReply
                : "\(modelReply) Not done: \(report.skippedReasons.joined(separator: " "))"
        } else {
            reply = settings.detailedReplies && report.didPerformAnything
                ? "\(summary) Every change is a normal edit, so you can undo or adjust it on the timeline."
                : summary
        }
        messages.append(AgentMessage(role: .assistant, text: reply))
    }

    private func promptWithContext(_ prompt: String, references: [AgentReference]) -> String {
        var context: [String] = []
        if !references.isEmpty {
            context.append("References:\n" + references.map { "- \($0.label)" }.joined(separator: "\n"))
        }
        let recentPrompts = memory.recentPrompts
        if !recentPrompts.isEmpty {
            context.append("Recent requests:\n" + recentPrompts.map { "- \($0)" }.joined(separator: "\n"))
        }
        guard !context.isEmpty else { return prompt }
        return prompt + "\n\n" + context.joined(separator: "\n\n")
    }

    private func recordMemory(prompt: String, summary: String) {
        memory.record(prompt: prompt, summary: summary)
        do {
            try memoryStore.save(memory)
            memoryError = nil
        } catch {
            memoryError = error.localizedDescription
        }
    }

    private static func loadAutoAllowCategories(from defaults: UserDefaults) -> Set<AgentActionCategory> {
        guard let stored = defaults.array(forKey: autoAllowCategoriesKey) as? [String] else {
            return Set(AgentActionCategory.allCases)
        }
        return Set(stored.compactMap(AgentActionCategory.init(rawValue:)))
    }

    private func saveSettings() {
        defaults.set(settings.autoApplyEdits, forKey: Self.autoApplyKey)
        defaults.set(settings.detailedReplies, forKey: Self.detailedRepliesKey)
        defaults.set(
            settings.autoAllowCategories.map(\.rawValue).sorted(),
            forKey: Self.autoAllowCategoriesKey
        )
    }
}
