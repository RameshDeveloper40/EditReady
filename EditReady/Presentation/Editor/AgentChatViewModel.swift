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
            let plan = try await interpret(trimmed)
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

    private func interpret(_ prompt: String) async throws -> AgentPlan {
        guard let modelInterpreter else {
            return try InterpretAgentCommandUseCase().execute(prompt: prompt)
        }
        do {
            return try await modelInterpreter.interpret(prompt: prompt)
        } catch let error as InvalidAgentPlanError {
            throw error
        } catch {
            return try InterpretAgentCommandUseCase().execute(prompt: prompt)
        }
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
