import Foundation
import Testing
@testable import EditReady

@MainActor
private final class RecordingAgentEditorActions: AgentEditorActions {
    var executedCommands: [String] = []

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }
    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }
    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record(offset < 0 ? "moveLeft" : "moveRight") }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        record("trim-\(edge)-\(seconds)")
    }
    func undo() async -> AgentActionOutcome { record("undo") }
    func redo() async -> AgentActionOutcome { record("redo") }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record(visible ? "captionsOn" : "captionsOff") }
    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return record("fillers")
        case .splitAtPlayhead: return record("split")
        case .deleteSelectedClip: return record("delete")
        case .moveSelectedClipLeft: return record("moveLeft")
        case .moveSelectedClipRight: return record("moveRight")
        case .trimSelectedLeading(let seconds): return record("trim-\(TimelineClipEdge.leading)-\(seconds)")
        case .trimSelectedTrailing(let seconds): return record("trim-\(TimelineClipEdge.trailing)-\(seconds)")
        case .undo: return record("undo")
        case .redo: return record("redo")
        case .showCaptions: return record("captionsOn")
        case .hideCaptions: return record("captionsOff")
        case .transcribeSelectedAsset: return record("transcribe")
        default: return .skipped("Not stubbed.")
        }
    }
}

private struct MemoryAwareInterpreter: AgentCommandInterpreting {
    func interpret(prompt: String) async throws -> AgentPlan {
        if prompt.contains("Recent requests:") {
            return AgentPlan(commands: [.undo], summary: "Undid the last edit.")
        }
        return AgentPlan(commands: [.redo], summary: "Redid the edit.")
    }
}

@Suite("Agent memory")
struct AgentMemoryTests {
    @Test func recordKeepsNewestFirstAndCapsEntries() {
        var memory = AgentMemory()
        for index in 0..<(AgentMemory.maximumEntryCount + 5) {
            memory.record(prompt: "request \(index)", summary: nil)
        }
        #expect(memory.entries.count == AgentMemory.maximumEntryCount)
        #expect(memory.entries.first?.prompt == "request \(AgentMemory.maximumEntryCount + 4)")
        #expect(memory.entries.last?.prompt == "request 5")
    }

    @Test func recentPromptsAreLimitedForContext() {
        var memory = AgentMemory()
        for index in 0..<10 {
            memory.record(prompt: "request \(index)", summary: nil)
        }
        #expect(memory.recentPrompts.count == AgentMemory.contextEntryCount)
        #expect(memory.recentPrompts.first == "request 9")
    }

    @Test func clearRemovesEverything() {
        var memory = AgentMemory()
        memory.record(prompt: "split", summary: "Split.")
        memory.clear()
        #expect(memory.entries.isEmpty)
    }

    @Test func memoryRoundTripsThroughJSON() throws {
        var memory = AgentMemory()
        memory.record(prompt: "remove fillers", summary: "Removed filler words.")
        let data = try JSONEncoder().encode(memory)
        let decoded = try JSONDecoder().decode(AgentMemory.self, from: data)
        #expect(decoded == memory)
    }
}

@Suite("Agent memory persistence")
@MainActor
struct AgentMemoryPersistenceTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "agent-memory-tests-\(UUID().uuidString)")!
    }

    @Test func memoryRoundTripsThroughUserDefaults() throws {
        let defaults = makeDefaults()
        let store = UserDefaultsAgentMemoryStore(defaults: defaults)
        #expect(try store.load().entries.isEmpty)

        var memory = AgentMemory()
        memory.record(prompt: "split here", summary: "Split at the playhead.")
        try store.save(memory)

        #expect(try UserDefaultsAgentMemoryStore(defaults: defaults).load() == memory)
    }

    @Test func corruptMemoryThrowsDescriptiveError() {
        let defaults = makeDefaults()
        defaults.set(Data("not json".utf8), forKey: "agent.memory")
        let store = UserDefaultsAgentMemoryStore(defaults: defaults)
        #expect(throws: AgentMemoryStoreError.self) {
            try store.load()
        }
    }
}

@Suite("Agent memory and settings flow")
@MainActor
struct AgentMemoryFlowTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "agent-flow-tests-\(UUID().uuidString)")!
    }

    private func makeViewModel(
        actions: RecordingAgentEditorActions? = nil,
        memoryStore: StubAgentMemoryStore? = nil,
        defaults: UserDefaults,
        interpreter: (any AgentCommandInterpreting)? = nil
    ) -> AgentChatViewModel {
        let resolvedActions = actions ?? RecordingAgentEditorActions()
        let resolvedMemoryStore = memoryStore ?? StubAgentMemoryStore()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: resolvedActions,
            memoryStore: resolvedMemoryStore,
            defaults: defaults,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
    }

    @Test func sendRecordsRequestInMemory() async {
        let memoryStore = StubAgentMemoryStore()
        let viewModel = makeViewModel(memoryStore: memoryStore, defaults: makeDefaults())

        await viewModel.send("undo")

        #expect(viewModel.memory.entries.first?.prompt == "undo")
        #expect(memoryStore.savedMemories.last?.entries.first?.prompt == "undo")
    }

    @Test func clearMemoryPersistsEmptyMemory() async {
        let memoryStore = StubAgentMemoryStore()
        let viewModel = makeViewModel(memoryStore: memoryStore, defaults: makeDefaults())
        await viewModel.send("undo")

        viewModel.clearMemory()

        #expect(viewModel.memory.entries.isEmpty)
        #expect(memoryStore.memory.entries.isEmpty)
    }

    @Test func memorySaveFailureSurfacesError() async {
        let memoryStore = StubAgentMemoryStore()
        memoryStore.saveError = AgentMemoryStoreError.unreadable(reason: "disk")
        let viewModel = makeViewModel(memoryStore: memoryStore, defaults: makeDefaults())

        await viewModel.send("undo")

        #expect(viewModel.memoryError != nil)
    }

    @Test func memoryContextIsSentToModelInterpreter() async {
        let memoryStore = StubAgentMemoryStore()
        var memory = AgentMemory()
        memory.record(prompt: "earlier request", summary: nil)
        memoryStore.memory = memory
        let actions = RecordingAgentEditorActions()
        let viewModel = makeViewModel(
            actions: actions,
            memoryStore: memoryStore,
            defaults: makeDefaults(),
            interpreter: MemoryAwareInterpreter()
        )

        await viewModel.send("do the next thing")

        #expect(actions.executedCommands == ["undo"])
    }

    @Test func disallowedCategoryIsHeldForApproval() async {
        let actions = RecordingAgentEditorActions()
        let viewModel = makeViewModel(
            actions: actions,
            defaults: makeDefaults(),
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.splitAtPlayhead, .showCaptions], summary: "Split. Turned captions on."))
            )
        )
        viewModel.setCategoryAutoAllowed(false, for: .captions)

        await viewModel.send("split and show captions")

        #expect(actions.executedCommands == ["split"])
        #expect(viewModel.pendingPlan?.commands == [.showCaptions])
    }

    @Test func allowedCategoriesRunWithoutApproval() async {
        let actions = RecordingAgentEditorActions()
        let viewModel = makeViewModel(
            actions: actions,
            defaults: makeDefaults(),
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.splitAtPlayhead, .showCaptions], summary: "Split. Turned captions on."))
            )
        )

        await viewModel.send("split and show captions")

        #expect(actions.executedCommands == ["split", "captionsOn"])
        #expect(viewModel.pendingPlan == nil)
    }

    @Test func autoAllowCategoriesPersistAcrossInstances() async {
        let defaults = makeDefaults()
        let first = makeViewModel(defaults: defaults)
        first.setCategoryAutoAllowed(false, for: .transcription)

        let second = makeViewModel(defaults: defaults)

        #expect(!second.isCategoryAutoAllowed(.transcription))
        #expect(second.isCategoryAutoAllowed(.editing))
    }

    @Test func incompleteModelConfigurationFallsBackToOfflineParser() async {
        let actions = RecordingAgentEditorActions()
        let viewModel = makeViewModel(actions: actions, defaults: makeDefaults())

        await viewModel.send("undo")

        #expect(actions.executedCommands == ["undo"])
    }
}
