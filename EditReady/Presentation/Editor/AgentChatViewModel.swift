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

    private(set) var messages: [AgentMessage]
    private(set) var pendingPlan: AgentPlan?
    var prompt = ""
    var settings: AgentSettings {
        didSet { saveSettings() }
    }

    private let editor: any AgentEditorActions
    private let defaults: UserDefaults

    init(editor: any AgentEditorActions, defaults: UserDefaults = .standard) {
        self.editor = editor
        self.defaults = defaults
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
            let plan = try InterpretAgentCommandUseCase().execute(prompt: trimmed)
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

    private func apply(_ plan: AgentPlan) async {
        for command in plan.commands {
            await execute(command)
        }
        let reply = settings.detailedReplies
            ? "\(plan.summary) Every change is a normal edit, so you can undo or adjust it on the timeline."
            : plan.summary
        messages.append(AgentMessage(role: .assistant, text: reply))
    }

    private func execute(_ command: AgentCommand) async {
        switch command {
        case .removeFillerWords:
            await editor.removeFillerWordsFromTranscript()
        case .splitAtPlayhead:
            await editor.splitAtPlayhead()
        case .deleteSelectedClip:
            await editor.deleteSelectedClip()
        case .moveSelectedClipLeft:
            await editor.moveSelectedClip(offset: -1)
        case .moveSelectedClipRight:
            await editor.moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds):
            await editor.trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds):
            await editor.trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo:
            await editor.undo()
        case .redo:
            await editor.redo()
        case .showCaptions:
            editor.setCaptionsVisible(true)
        case .hideCaptions:
            editor.setCaptionsVisible(false)
        case .transcribeSelectedAsset:
            await editor.transcribeSelectedAsset()
        }
    }

    private func saveSettings() {
        defaults.set(settings.autoApplyEdits, forKey: Self.autoApplyKey)
        defaults.set(settings.detailedReplies, forKey: Self.detailedRepliesKey)
    }
}
