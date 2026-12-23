import Foundation
import SwiftUI
import Testing
@testable import EditReady

private actor PanelRenderGate {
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

private struct GatedPanelInterpreter: AgentCommandInterpreting {
    let gate: PanelRenderGate

    func interpret(prompt: String) async throws -> AgentPlan {
        await gate.wait()
        return AgentPlan(commands: [.undo], summary: "Undid the last edit.")
    }
}

@MainActor
private final class GatedLinkFetcher: WebPageLinkFetcher {
    var page: FetchedWebPage?
    private(set) var isFetching = false
    private var fetchContinuation: CheckedContinuation<Void, Never>?

    func fetchPage(from link: URL) async throws -> FetchedWebPage {
        isFetching = true
        await withCheckedContinuation { continuation in
            fetchContinuation = continuation
        }
        guard let page else { throw WebPageLinkError.unreadablePage }
        return page
    }

    func release() {
        fetchContinuation?.resume()
        fetchContinuation = nil
    }

    func waitUntilFetching() async {
        while !isFetching {
            await Task.yield()
        }
    }
}

@Suite("Agent chat panel view")
@MainActor
struct AgentChatPanelViewTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AgentChatPanelViewTests.\(UUID().uuidString)")!
    }

    private func makeChat(
        actions: any AgentEditorActions,
        interpreter: (any AgentCommandInterpreting)? = nil,
        memoryStore: StubAgentMemoryStore = StubAgentMemoryStore(),
        modelConfigurationStore: StubAgentModelConfigurationStore = StubAgentModelConfigurationStore(),
        linkFetcher: any WebPageLinkFetcher = UnavailableWebPageLinkFetcher()
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: actions,
            memoryStore: memoryStore,
            defaults: makeDefaults(),
            modelConfigurationStore: modelConfigurationStore,
            interpreterFactory: factory,
            linkFetcher: linkFetcher
        )
    }

    private func renderPanel(_ chat: AgentChatViewModel, mentions: [AgentMention] = []) {
        ViewHost.render(
            AgentChatPanelView(
                viewModel: chat,
                onAttachSelection: {},
                mentionCandidates: { mentions }
            )
        )
    }

    private func waitUntil(_ condition: @escaping () -> Bool) async {
        for _ in 0..<2000 where !condition() {
            await Task.yield()
        }
    }

    @Test func rendersEmptyStateWithSuggestions() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)

        renderPanel(chat)

        #expect(chat.messages.count == 1)
        #expect(chat.pendingPlan == nil)
        editor.tearDown()
    }

    @Test func rendersMessageListAfterSend() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.inspectTimeline], summary: "Read the timeline."))
            )
        )

        await chat.send("what is on the timeline")

        #expect(chat.messages.count > 1)
        #expect(chat.messages.last?.role == .assistant)
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersPendingPlanProposal() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(
                outcome: .plan(AgentPlan(commands: [.undo], summary: "Undid the last edit."))
            )
        )
        chat.settings.autoApplyEdits = false

        await chat.send("undo")

        #expect(chat.pendingPlan != nil)
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersErrorBubble() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(outcome: .requestFailure)
        )

        await chat.send("Make it cinematic")

        #expect(chat.messages.last?.role == .error)
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersAttachedReferencesAndLinkError() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)
        chat.attachReferences([
            .project(name: "Demo"),
            .clip(id: UUID(), name: "Intro", range: TimeRange(start: 0, duration: 2)),
            .playhead(seconds: 12)
        ])
        chat.linkDraft = "not a url"

        await chat.ingestLink()

        #expect(chat.attachedReferences.count == 3)
        #expect(chat.linkError != nil)
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersRunningAndQueuedPrompts() async {
        let editor = TestHarness().makeViewModel()
        let gate = PanelRenderGate()
        let chat = makeChat(actions: editor, interpreter: GatedPanelInterpreter(gate: gate))

        let firstRun = Task { await chat.send("first") }
        for _ in 0..<1000 where !chat.isRunning {
            await Task.yield()
        }
        #expect(chat.isRunning)
        renderPanel(chat)

        await chat.send("second")
        #expect(chat.queuedPrompts.count == 1)
        renderPanel(chat)

        await gate.open()
        await firstRun.value
        #expect(!chat.isRunning)
        #expect(chat.queuedPrompts.isEmpty)
        editor.tearDown()
    }

    @Test func rendersConversationHistoryAndSettingsSheetFlag() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)
        await chat.send("undo")
        chat.newChat()
        chat.isShowingModelSettings = true

        #expect(chat.conversations.count >= 2)
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersComposerWithPromptAndMentionCandidates() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(actions: editor)
        chat.prompt = "@Intro"
        let mention = AgentMention(
            id: "asset-Intro",
            label: "Intro",
            kind: .asset,
            reference: .clip(id: UUID(), name: "Intro", range: TimeRange(start: 0, duration: 3))
        )

        renderPanel(chat, mentions: [mention])

        #expect(chat.prompt == "@Intro")
        editor.tearDown()
    }

    @Test func rendersStopBeforeApplying() async {
        let editor = TestHarness().makeViewModel()
        let gate = PanelRenderGate()
        let chat = makeChat(actions: editor, interpreter: GatedPanelInterpreter(gate: gate))

        let run = Task { await chat.send("undo") }
        for _ in 0..<1000 where !chat.isRunning {
            await Task.yield()
        }
        chat.stop()
        await gate.open()
        await run.value

        #expect(!chat.isRunning)
        #expect(chat.queuedPrompts.isEmpty)
        #expect(chat.messages.last?.role == .assistant)
        #expect(chat.messages.last?.text == "Stopped before applying: Undid the last edit.")
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersHeldCommandsAwaitingApproval() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChat(
            actions: editor,
            interpreter: StubAgentInterpreter(
                outcome: .plan(
                    AgentPlan(
                        commands: [.seekPlayhead(seconds: 0), .undo],
                        summary: "Moved the playhead. Undid the last edit."
                    )
                )
            )
        )
        chat.setCategoryAutoAllowed(false, for: .history)

        await chat.send("move then undo")

        #expect(chat.pendingPlan?.commands == [.undo])
        #expect(chat.messages.last?.text.contains("Waiting for approval") == true)
        renderPanel(chat)

        await chat.applyPendingPlan()

        #expect(chat.pendingPlan == nil)
        #expect(chat.messages.last?.text == "Nothing changed. Nothing to undo.")
        renderPanel(chat)
        editor.tearDown()
    }

    @Test func rendersLinkIngestionInProgress() async {
        let editor = TestHarness().makeViewModel()
        let fetcher = GatedLinkFetcher()
        fetcher.page = FetchedWebPage(
            content: WebPageContent(
                url: URL(string: "https://acme.example.com")!,
                title: "Acme",
                summary: "",
                brandColors: [],
                imageURLs: [],
                text: ""
            ),
            imageFiles: [],
            failedImageCount: 0
        )
        let chat = makeChat(actions: editor, linkFetcher: fetcher)
        chat.linkDraft = "https://acme.example.com"

        let ingestion = Task { await chat.ingestLink() }
        await fetcher.waitUntilFetching()

        #expect(chat.isIngestingLink)
        renderPanel(chat)

        fetcher.release()
        await ingestion.value

        #expect(!chat.isIngestingLink)
        #expect(chat.linkError == nil)
        #expect(chat.attachedReferences.contains { reference in
            if case .link = reference { return true }
            return false
        })
        #expect(chat.messages.last?.text == "Fetched \"Acme\" from acme.example.com.")
        renderPanel(chat)
        editor.tearDown()
    }


}
