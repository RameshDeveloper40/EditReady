import Foundation
import Observation

@MainActor
protocol AgentEditorActions {
    func removeFillerWordsFromTranscript() async
    func splitAtPlayhead() async
    func deleteSelectedClip() async
    func moveSelectedClip(offset: Int) async
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async
    func undo() async
    func redo() async
    func setCaptionsVisible(_ visible: Bool)
    func transcribeSelectedAsset() async
}

struct AgentSettings: Equatable {
    var autoApplyEdits = true
    var detailedReplies = false
}

struct AgentMessage: Identifiable, Equatable {
    enum Role {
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
    private static let maximumReferenceCount = 8

    private(set) var messages: [AgentMessage]
    private(set) var pendingPlan: AgentPlan?
    var prompt = ""
    var attachedReferences: [AgentReference] = []
    var modelConfiguration = AgentModelConfiguration.empty
    var isShowingModelSettings = false
    var modelSettingsError: String?
    var settings: AgentSettings {
        didSet { saveSettings() }
    }

    private let editor: any AgentEditorActions
    private let defaults: UserDefaults
    private let modelConfigurationStore: any AgentModelConfigurationStore
    private let interpreterFactory: any AgentCommandInterpreterFactory
    private var modelInterpreter: (any AgentCommandInterpreting)?

    init(
        editor: any AgentEditorActions,
        defaults: UserDefaults = .standard,
        modelConfigurationStore: any AgentModelConfigurationStore,
        interpreterFactory: any AgentCommandInterpreterFactory
    ) {
        self.editor = editor
        self.defaults = defaults
        self.modelConfigurationStore = modelConfigurationStore
        self.interpreterFactory = interpreterFactory
        settings = AgentSettings(
            autoApplyEdits: defaults.object(forKey: Self.autoApplyKey) as? Bool ?? true,
            detailedReplies: defaults.object(forKey: Self.detailedRepliesKey) as? Bool ?? false
        )
        messages = [
            AgentMessage(
                role: .assistant,
                text: "Tell me what to change in the edit. I can remove filler words, split, trim, move clips, toggle captions, transcribe and undo."
            )
        ]
        modelConfiguration = (try? modelConfigurationStore.load()) ?? .empty
        modelInterpreter = interpreterFactory.makeInterpreter(configuration: modelConfiguration)
    }

    func send() async {
        await send(prompt)
    }

    func send(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        prompt = ""
        messages.append(AgentMessage(role: .user, text: trimmed))
        do {
            let plan = try await interpret(trimmed, references: attachedReferences)
            attachedReferences.removeAll()
            if settings.autoApplyEdits {
                await apply(plan)
            } else {
                pendingPlan = plan
                messages.append(AgentMessage(role: .assistant, text: "\(plan.summary) Apply?"))
            }
        } catch {
            messages.append(AgentMessage(role: .error, text: error.localizedDescription))
        }
    }

    func saveModelSettings() {
        do {
            try modelConfigurationStore.save(modelConfiguration)
            modelInterpreter = interpreterFactory.makeInterpreter(configuration: modelConfiguration)
            modelSettingsError = nil
            isShowingModelSettings = false
        } catch {
            modelSettingsError = error.localizedDescription
        }
    }

    func applyPendingPlan() async {
        guard let plan = pendingPlan else { return }
        pendingPlan = nil
        await apply(plan)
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

    private func interpret(_ prompt: String, references: [AgentReference]) async throws -> AgentPlan {
        guard let modelInterpreter else {
            return try InterpretAgentCommandUseCase().execute(prompt: prompt).naming(references)
        }
        do {
            let modelPrompt = references.isEmpty
                ? prompt
                : prompt + "\n\nReferences:\n" + references.map { "- \($0.label)" }.joined(separator: "\n")
            return try await modelInterpreter.interpret(prompt: modelPrompt).naming(references)
        } catch let error as InvalidAgentPlanError {
            throw error
        } catch {
            return try InterpretAgentCommandUseCase().execute(prompt: prompt).naming(references)
        }
    }

    private func apply(_ plan: AgentPlan) async {
        for command in plan.commands {
            await AgentCommandRunner.run(command, on: editor)
        }
        let reply = settings.detailedReplies
            ? "\(plan.summary) Every change is a normal edit, so you can undo or adjust it on the timeline."
            : plan.summary
        messages.append(AgentMessage(role: .assistant, text: reply))
    }

    private func saveSettings() {
        defaults.set(settings.autoApplyEdits, forKey: Self.autoApplyKey)
        defaults.set(settings.detailedReplies, forKey: Self.detailedRepliesKey)
    }
}
