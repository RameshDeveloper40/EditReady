import Foundation
import Synchronization
import Testing
@testable import EditReady

final class RecordingAgentInterpreter: AgentCommandInterpreting, Sendable {
    private let prompts = Mutex<[String]>([])
    private let plan: AgentPlan

    init(plan: AgentPlan) {
        self.plan = plan
    }

    var receivedPrompts: [String] {
        prompts.withLock { $0 }
    }

    func interpret(prompt: String) async throws -> AgentPlan {
        prompts.withLock { $0.append(prompt) }
        return plan
    }
}

@Suite("Agent references")
@MainActor
struct AgentReferenceTests {
    private func makeChatViewModel(
        actions: any AgentEditorActions,
        interpreter: (any AgentCommandInterpreting)? = nil
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = interpreter
        return AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: UserDefaults(suiteName: "AgentReferenceTests.\(UUID().uuidString)")!,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
    }

    @Test func referenceIDsAreStablePerSelection() {
        let clipID = UUID()
        let first = AgentReference.clip(id: clipID, name: "A", range: TimeRange(start: 0, duration: 1))
        let second = AgentReference.clip(id: clipID, name: "B", range: TimeRange(start: 0, duration: 2))

        #expect(first.id == second.id)
        #expect(!first.label.isEmpty)
        #expect(first.label.contains("A"))
    }

    @Test func everyReferenceKindHasADescriptiveLabel() {
        let range = TimeRange(start: 1, duration: 2)

        #expect(AgentReference.audioClip(id: UUID(), name: "VO", range: range).label.hasPrefix("audio \"VO\" at "))
        #expect(AgentReference.title(id: UUID(), name: "Intro", range: range).label.hasPrefix("title \"Intro\" at "))
        #expect(
            AgentReference.transcriptWord(wordID: UUID(), text: "hello", range: range)
                .label.hasPrefix("transcript word \"hello\" at ")
        )
    }

    @Test func attachingSelectionsDedupes() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)

        chat.attachReferences(editor.currentAgentReferences())
        chat.attachReferences(editor.currentAgentReferences())

        #expect(chat.attachedReferences.map(\.id) == ["playhead"])
        editor.tearDown()
    }

    @Test func attachingCapsTheReferenceList() {
        let chat = makeChatViewModel(actions: TestHarness().makeViewModel())
        let references = (0..<10).map { index in
            AgentReference.clip(
                id: UUID(),
                name: "Clip \(index)",
                range: TimeRange(start: Double(index), duration: 1)
            )
        }

        chat.attachReferences(references)

        #expect(chat.attachedReferences.count == 8)
    }

    @Test func clipSelectionAttachesNamedClipReference() async {
        let harness = TestHarness()
        let editor = harness.makeViewModel()
        await editor.importMedia(from: [URL(fileURLWithPath: "/tmp/Intro.mov")])
        await editor.addAssetToTimeline(editor.assets[0])
        editor.selectClip(id: editor.timeline.clips[0].id)
        let chat = makeChatViewModel(actions: editor)

        chat.attachReferences(editor.currentAgentReferences())

        let clipReference = chat.attachedReferences.first { $0.id.hasPrefix("clip-") }
        #expect(clipReference?.label.contains("Intro") == true)
        editor.tearDown()
    }

    @Test func referencesSurviveUndoAndPanelState() async {
        let harness = TestHarness()
        let editor = harness.makeViewModel()
        await editor.addAssetToTimeline(MediaAsset(name: "Intro", duration: 4, kind: .video))
        editor.selectClip(id: editor.timeline.clips[0].id)
        let chat = makeChatViewModel(actions: editor)
        chat.attachReferences(editor.currentAgentReferences())
        let attached = chat.attachedReferences

        await editor.undo()

        #expect(editor.timeline.clips.isEmpty)
        #expect(chat.attachedReferences == attached)
        editor.tearDown()
    }

    @Test func modelPromptIncludesReferencesAndPlanNamesThem() async {
        let editor = TestHarness().makeViewModel()
        let interpreter = RecordingAgentInterpreter(
            plan: AgentPlan(commands: [.undo], summary: "Undid the last edit.")
        )
        let chat = makeChatViewModel(actions: editor, interpreter: interpreter)
        chat.attachReferences([
            .clip(id: UUID(), name: "Intro", range: TimeRange(start: 0, duration: 2))
        ])
        await editor.addAssetToTimeline(MediaAsset(name: "Intro", duration: 2, kind: .video))

        await chat.send("undo")

        let prompt = interpreter.receivedPrompts.first
        #expect(prompt?.contains("References:") == true)
        #expect(prompt?.contains("Intro") == true)
        #expect(chat.messages.last?.text.contains("clip \"Intro\"") == true)
        #expect(chat.attachedReferences.isEmpty)
        editor.tearDown()
    }

    @Test func offlinePlanAlsoNamesReferences() async {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)
        chat.attachReferences([.playhead(seconds: 12)])
        await editor.addAssetToTimeline(MediaAsset(name: "Intro", duration: 2, kind: .video))

        await chat.send("undo")

        #expect(chat.messages.last?.text.contains("playhead at") == true)
        editor.tearDown()
    }

    @Test func removingReferenceById() {
        let editor = TestHarness().makeViewModel()
        let chat = makeChatViewModel(actions: editor)
        chat.attachReferences([.playhead(seconds: 3)])

        chat.removeReference(id: "playhead")

        #expect(chat.attachedReferences.isEmpty)
        editor.tearDown()
    }
}
