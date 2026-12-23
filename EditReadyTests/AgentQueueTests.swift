import Foundation
import Testing
@testable import EditReady

private actor AsyncGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func open() {
        isOpen = true
        for waiter in waiters {
            waiter.resume()
        }
        waiters.removeAll()
    }
}

private struct GatedInterpreter: AgentCommandInterpreting {
    let gate: AsyncGate

    func interpret(prompt: String) async throws -> AgentPlan {
        await gate.wait()
        switch prompt.components(separatedBy: "\n\n").first ?? prompt {
        case "first":
            return AgentPlan(commands: [.splitAtPlayhead], summary: "Split at the playhead.")
        case "second":
            return AgentPlan(commands: [.redo], summary: "Redid the edit.")
        default:
            return AgentPlan(commands: [.undo], summary: "Undid the last edit.")
        }
    }
}

private actor CancellationProbe {
    private(set) var sawCancellation = false

    func record(cancelled: Bool) {
        sawCancellation = cancelled
    }
}

private struct ProbingInterpreter: AgentCommandInterpreting {
    let gate: AsyncGate
    let probe: CancellationProbe

    func interpret(prompt: String) async throws -> AgentPlan {
        await gate.wait()
        await probe.record(cancelled: Task.isCancelled)
        if Task.isCancelled {
            throw CancellationError()
        }
        return AgentPlan(commands: [.splitAtPlayhead], summary: "Split at the playhead.")
    }
}

@MainActor
private final class QueueRecordingActions: AgentEditorActions {
    var executedCommands: [String] = []
    var onCommand: ((String) -> Void)?

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        onCommand?(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }
    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }
    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record(offset < 0 ? "moveLeft" : "moveRight") }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome { record("trim") }
    func undo() async -> AgentActionOutcome { record("undo") }
    func redo() async -> AgentActionOutcome { record("redo") }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record(visible ? "captionsOn" : "captionsOff") }
    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return await removeFillerWordsFromTranscript()
        case .splitAtPlayhead: return await splitAtPlayhead()
        case .deleteSelectedClip: return await deleteSelectedClip()
        case .moveSelectedClipLeft: return await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight: return await moveSelectedClip(offset: 1)
        case .trimSelectedLeading, .trimSelectedTrailing: return await trimSelectedClip(edge: .leading, by: 1)
        case .undo: return await undo()
        case .redo: return await redo()
        case .showCaptions: return setCaptionsVisible(true)
        case .hideCaptions: return setCaptionsVisible(false)
        case .transcribeSelectedAsset: return await transcribeSelectedAsset()
        default: return .skipped("Not stubbed.")
        }
    }
}

@Suite("Agent prompt queue")
@MainActor
struct AgentQueueTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "agent-queue-tests-\(UUID().uuidString)")!
    }

    private func makeViewModel(
        actions: QueueRecordingActions,
        interpreter: any AgentCommandInterpreting
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
    }

    private func waitUntilRunning(_ viewModel: AgentChatViewModel) async {
        for _ in 0..<1000 where !viewModel.isRunning {
            await Task.yield()
        }
    }

    @Test func queuedPromptsRunInOrder() async {
        let gate = AsyncGate()
        let actions = QueueRecordingActions()
        let viewModel = makeViewModel(actions: actions, interpreter: GatedInterpreter(gate: gate))

        let firstRun = Task { await viewModel.send("first") }
        await waitUntilRunning(viewModel)
        await viewModel.send("second")
        #expect(viewModel.queuedPrompts.count == 1)

        await gate.open()
        await firstRun.value

        #expect(actions.executedCommands == ["split", "redo"])
        #expect(viewModel.queuedPrompts.isEmpty)
        #expect(!viewModel.isRunning)
    }

    @Test func stopCancelsInFlightRequest() async {
        let gate = AsyncGate()
        let probe = CancellationProbe()
        let actions = QueueRecordingActions()
        let viewModel = makeViewModel(
            actions: actions,
            interpreter: ProbingInterpreter(gate: gate, probe: probe)
        )

        let run = Task { await viewModel.send("first") }
        await waitUntilRunning(viewModel)
        viewModel.stop()
        await gate.open()
        await run.value

        #expect(await probe.sawCancellation)
        #expect(!viewModel.isRunning)
        #expect(viewModel.queuedPrompts.isEmpty)
        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.messages.allSatisfy { $0.role != .error })
    }

    @Test func removingQueuedPromptSkipsIt() async {
        let gate = AsyncGate()
        let actions = QueueRecordingActions()
        let viewModel = makeViewModel(actions: actions, interpreter: GatedInterpreter(gate: gate))

        let firstRun = Task { await viewModel.send("first") }
        await waitUntilRunning(viewModel)
        await viewModel.send("second")
        await viewModel.send("third")
        let removedPromptID = viewModel.queuedPrompts[0].id
        viewModel.removeQueuedPrompt(id: removedPromptID)
        #expect(viewModel.queuedPrompts.count == 1)

        await gate.open()
        await firstRun.value

        #expect(actions.executedCommands == ["split", "undo"])
    }

    @Test func stopCancelsRunAndClearsQueue() async {
        let gate = AsyncGate()
        let actions = QueueRecordingActions()
        let viewModel = makeViewModel(actions: actions, interpreter: GatedInterpreter(gate: gate))

        let run = Task { await viewModel.send("first") }
        await waitUntilRunning(viewModel)
        await viewModel.send("second")

        viewModel.stop()
        #expect(viewModel.queuedPrompts.isEmpty)

        await gate.open()
        await run.value

        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.messages.last?.text.contains("Stopped") == true)
    }

    @Test func stopDuringExecutionKeepsCompletedEdits() async {
        let actions = QueueRecordingActions()
        var viewModel: AgentChatViewModel?
        actions.onCommand = { name in
            if name == "split" { viewModel?.stop() }
        }
        viewModel = makeViewModel(
            actions: actions,
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.splitAtPlayhead, .showCaptions], summary: "Split. Turned captions on."))
            )
        )

        await viewModel?.send("split and captions")

        #expect(actions.executedCommands == ["split"])
        #expect(viewModel?.messages.last?.text.contains("Stopped") == true)
    }
}
