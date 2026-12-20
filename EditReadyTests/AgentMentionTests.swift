import Foundation
import Testing
@testable import EditReady

@Suite("Agent mentions")
@MainActor
struct AgentMentionTests {
    private func makeChatViewModel(
        actions: any AgentEditorActions,
        interpreter: (any AgentCommandInterpreting)? = nil
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: UserDefaults(suiteName: "AgentMentionTests.\(UUID().uuidString)")!,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
    }

    private func makeMention(label: String = "Intro") -> AgentMention {
        AgentMention(
            id: "asset-\(label)",
            label: label,
            kind: .asset,
            reference: .clip(id: UUID(), name: label, range: TimeRange(start: 0, duration: 3))
        )
    }

    @Test func resolveMentionsReplacesTokenAndAttachesReference() throws {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)
        let mention = makeMention()

        let resolved = try chat.resolveMentions(in: "trim @Intro please", candidates: [mention])

        #expect(resolved == "trim Intro please")
        #expect(chat.attachedReferences.contains(mention.reference))
        editor.tearDown()
    }

    @Test func resolveMentionsMatchesLongestLabelFirst() throws {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)
        let short = makeMention(label: "Intro")
        let long = makeMention(label: "Intro Take 2")

        let resolved = try chat.resolveMentions(in: "use @Intro Take 2", candidates: [short, long])

        #expect(resolved == "use Intro Take 2")
        #expect(chat.attachedReferences.contains(long.reference))
        editor.tearDown()
    }

    @Test func resolveMentionsThrowsForUnknownToken() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)

        #expect(throws: AgentMentionError.unknownMention("@Missing")) {
            try chat.resolveMentions(in: "edit @Missing now", candidates: [makeMention()])
        }
        editor.tearDown()
    }

    @Test func unknownMentionBlocksBeforeInterpretation() async {
        let editor = TestHarness().makeViewModel()
        let interpreter = RecordingAgentInterpreter(
            plan: AgentPlan(commands: [.undo], summary: "Undo.")
        )
        let chat = makeChatViewModel(actions: editor, interpreter: interpreter)

        await chat.sendWithMentions("edit @Missing", candidates: [])

        #expect(interpreter.receivedPrompts.isEmpty)
        #expect(chat.messages.last?.role == .error)
        #expect(chat.messages.last?.text.contains("Unknown reference") == true)
        editor.tearDown()
    }

    @Test func knownMentionResolvesThenSends() async {
        let editor = TestHarness().makeViewModel()
        let interpreter = RecordingAgentInterpreter(
            plan: AgentPlan(commands: [.undo], summary: "Undo.")
        )
        let chat = makeChatViewModel(actions: editor, interpreter: interpreter)
        await editor.addAssetToTimeline(MediaAsset(name: "Intro", duration: 2, kind: .video))

        await chat.sendWithMentions("undo @Intro", candidates: [makeMention()])

        #expect(interpreter.receivedPrompts.first?.contains("undo Intro") == true)
        #expect(chat.messages.last?.text.contains("clip \"Intro\"") == true)
        editor.tearDown()
    }

    @Test func mentionCandidatesIncludeProjectAssetsAndClips() async {
        let harness = TestHarness()
        let editor = harness.makeViewModel()
        await editor.importMedia(from: [URL(fileURLWithPath: "/tmp/Intro.mov")])
        await editor.addAssetToTimeline(editor.assets[0])

        let mentions = editor.agentMentionCandidates()

        #expect(mentions.contains { $0.kind == .project })
        #expect(mentions.contains { $0.kind == .asset && $0.label == "Intro" })
        #expect(mentions.contains { $0.kind == .clip })
        editor.tearDown()
    }
}
