import Foundation
import SwiftUI
import Testing
@testable import EditReady

private struct ModelSettingsSaveFailure: LocalizedError {
    var errorDescription: String? { "Could not save" }
}

private actor SettingsRenderGate {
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

private struct GatedModelInterpreter: AgentCommandInterpreting {
    let gate: SettingsRenderGate

    func interpret(prompt: String) async throws -> AgentPlan {
        await gate.wait()
        return AgentPlan(commands: [.undo], summary: "Undid the last edit.")
    }
}

@Suite("Agent model settings view")
@MainActor
struct AgentModelSettingsViewTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AgentModelSettingsViewTests.\(UUID().uuidString)")!
    }

    private func makeChat(
        actions: any AgentEditorActions,
        interpreter: (any AgentCommandInterpreting)? = nil,
        memoryStore: StubAgentMemoryStore = StubAgentMemoryStore(),
        modelConfigurationStore: StubAgentModelConfigurationStore = StubAgentModelConfigurationStore()
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: actions,
            memoryStore: memoryStore,
            defaults: makeDefaults(),
            modelConfigurationStore: modelConfigurationStore,
            interpreterFactory: factory
        )
    }

    private func renderSettings(_ chat: AgentChatViewModel) {
        ViewHost.render(
            AgentModelSettingsView(viewModel: chat),
            size: CGSize(width: 500, height: 900)
        )
    }

    @Test func rendersEmptyConfiguration() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)

        renderSettings(chat)

        #expect(chat.modelConfiguration == .empty)
        #expect(chat.memory.entries.isEmpty)
        editor.tearDown()
    }

    @Test func rendersRemoteAndLoopbackConfigurations() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)

        chat.modelConfiguration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "smart-model",
            apiKey: "secret-key",
            temperature: 1.4
        )
        #expect(chat.modelConfiguration.requiresAPIKey)
        renderSettings(chat)

        chat.modelConfiguration = AgentModelConfiguration(
            endpointURL: "http://localhost:1234/v1/chat/completions",
            modelName: "local-model",
            temperature: 0.3
        )
        #expect(!chat.modelConfiguration.requiresAPIKey)
        renderSettings(chat)
        editor.tearDown()
    }

    @Test func rendersPopulatedMemoryAndClearedMemory() {
        let editor = TestHarness().makeViewModel()
        let memoryStore = StubAgentMemoryStore()
        var memory = AgentMemory()
        memory.record(prompt: "remove the ums", summary: "Removed filler words.")
        memory.record(prompt: "split here", summary: nil)
        memoryStore.memory = memory
        let chat = makeChat(actions: editor, memoryStore: memoryStore)

        #expect(chat.memory.entries.count == 2)
        renderSettings(chat)

        chat.clearMemory()
        #expect(chat.memory.entries.isEmpty)
        renderSettings(chat)
        editor.tearDown()
    }

    @Test func rendersMemoryLoadError() {
        let editor = TestHarness().makeViewModel()
        let memoryStore = StubAgentMemoryStore()
        memoryStore.loadError = AgentMemoryStoreError.unreadable(reason: "disk")
        let chat = makeChat(actions: editor, memoryStore: memoryStore)

        #expect(chat.memoryError != nil)
        renderSettings(chat)
        editor.tearDown()
    }

    @Test func rendersModelSettingsSaveError() {
        let editor = TestHarness().makeViewModel()
        let store = StubAgentModelConfigurationStore()
        store.saveError = ModelSettingsSaveFailure()
        let chat = makeChat(actions: editor, modelConfigurationStore: store)
        chat.isShowingModelSettings = true
        chat.modelConfiguration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "smart-model",
            apiKey: "secret-key"
        )

        chat.saveModelSettings()

        #expect(chat.modelSettingsError == "Could not save")
        #expect(chat.isShowingModelSettings)
        renderSettings(chat)
        editor.tearDown()
    }

    @Test func rendersModelConnectionSuccessAndFailure() async {
        let editor = TestHarness().makeViewModel()
        let configuration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "smart-model",
            apiKey: "secret-key"
        )

        let successChat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.undo], summary: "Undid the last edit."))
            )
        )
        await successChat.testModelConnection(configuration: configuration)
        #expect(
            successChat.modelConnectionResult
                == .success("Connected. The model replied: Undid the last edit.")
        )
        renderSettings(successChat)

        let failureChat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(outcome: .requestFailure)
        )
        await failureChat.testModelConnection(configuration: configuration)
        #expect(
            failureChat.modelConnectionResult
                == .failure(AgentInterpretationError.requestFailed(statusCode: 500, detail: nil).localizedDescription)
        )
        renderSettings(failureChat)
        editor.tearDown()
    }

    @Test func rendersWithoutInterpreterConnectionGuidance() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)

        await chat.testModelConnection(configuration: .empty)

        #expect(chat.modelConnectionResult == .failure("Set an endpoint URL, a model and an API key first."))
        renderSettings(chat)
        editor.tearDown()
    }

    @Test(arguments: AgentActionCategory.allCases)
    func rendersAutoAllowCategoryToggledOff(category: AgentActionCategory) {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)

        chat.setCategoryAutoAllowed(false, for: category)

        #expect(!chat.isCategoryAutoAllowed(category))
        renderSettings(chat)
        editor.tearDown()
    }

    @Test func rendersConnectionTestInProgress() async {
        let editor = TestHarness().makeViewModel()
        let gate = SettingsRenderGate()
        let chat = makeChat(actions: editor, interpreter: GatedModelInterpreter(gate: gate))
        let configuration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "smart-model",
            apiKey: "secret-key"
        )

        let connectionTest = Task { await chat.testModelConnection(configuration: configuration) }
        for _ in 0..<1000 where !chat.isTestingModelConnection {
            await Task.yield()
        }

        #expect(chat.isTestingModelConnection)
        #expect(chat.modelConnectionResult == nil)
        renderSettings(chat)

        await gate.open()
        await connectionTest.value

        #expect(!chat.isTestingModelConnection)
        #expect(chat.modelConnectionResult == .success("Connected. The model replied: Undid the last edit."))
        editor.tearDown()
    }

    @Test func rendersMemoryCappedAtDisplayLimit() {
        let editor = TestHarness().makeViewModel()
        let memoryStore = StubAgentMemoryStore()
        var memory = AgentMemory()
        for index in 0..<7 {
            memory.record(prompt: "request \(index)", summary: nil)
        }
        memoryStore.memory = memory
        let chat = makeChat(actions: editor, memoryStore: memoryStore)

        #expect(chat.memory.entries.count == 7)
        renderSettings(chat)
        editor.tearDown()
    }

}
