import Foundation
import Testing
@testable import EditReady

final class StubHistoryEditorActions: AgentEditorActions {
    var executedCommands: [String] = []

    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }

    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }

    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }

    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record("move") }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        record("trim")
    }

    func undo() async -> AgentActionOutcome { record("undo") }

    func redo() async -> AgentActionOutcome { record("redo") }

    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record("captions") }

    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func timelineDescription() -> String { "Timeline: history stub." }

    func mediaDescription() -> String { "Media pool: history stub." }

    func transcriptDescription() -> String { "Transcript: history stub." }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return record("fillers")
        case .splitAtPlayhead: return record("split")
        case .deleteSelectedClip: return record("delete")
        case .moveSelectedClipLeft, .moveSelectedClipRight: return record("move")
        case .trimSelectedLeading, .trimSelectedTrailing: return record("trim")
        case .undo: return record("undo")
        case .redo: return record("redo")
        case .showCaptions, .hideCaptions: return record("captions")
        case .transcribeSelectedAsset: return record("transcribe")
        case .inspectTimeline: return .answered(timelineDescription())
        case .inspectMedia: return .answered(mediaDescription())
        case .inspectTranscript: return .answered(transcriptDescription())
        default: return .skipped("Not stubbed.")
        }
    }
}

@Suite("Agent chat history")
@MainActor
struct AgentChatHistoryTests {
    private func makeChannel(_ name: String) -> UserDefaults {
        UserDefaults(suiteName: "AgentHistoryTests.\(name).\(UUID().uuidString)")!
    }

    private func makeViewModel(
        store: any AgentConversationStore,
        settingsDefaults: UserDefaults
    ) -> AgentChatViewModel {
        AgentChatViewModel(
            editor: StubHistoryEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: settingsDefaults,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory(),
            conversationStore: store
        )
    }

    @Test func newChatStartsFreshAndKeepsTheOldConversation() async {
        let store = UserDefaultsAgentConversationStore(defaults: makeChannel("store"))
        let viewModel = makeViewModel(store: store, settingsDefaults: makeChannel("settings"))

        await viewModel.send("Undo")
        let firstConversationID = viewModel.currentConversationID
        #expect(viewModel.messages.contains { $0.text == "Undid the last edit." })

        viewModel.newChat()

        #expect(viewModel.conversations.count == 2)
        #expect(viewModel.messages.count == 1)
        #expect(viewModel.messages.first?.text == AgentChatViewModel.welcomeMessage.text)

        viewModel.selectConversation(id: firstConversationID)

        #expect(viewModel.messages.contains { $0.text == "Undo" })
        #expect(viewModel.messages.contains { $0.text == "Undid the last edit." })
    }

    @Test func conversationsPersistAcrossInstances() async {
        let channel = makeChannel("persist")
        let store = UserDefaultsAgentConversationStore(defaults: channel)
        let first = makeViewModel(store: store, settingsDefaults: makeChannel("settings-first"))

        await first.send("Split at playhead")
        first.newChat()
        await first.send("Redo")

        let second = makeViewModel(store: store, settingsDefaults: makeChannel("settings-second"))

        #expect(second.conversations.count == 2)
        let titles = second.conversations.map(\.title)
        #expect(titles.contains("Split at playhead"))
        #expect(titles.contains("Redo"))
    }

    @Test func conversationTitleUsesTheFirstUserMessage() async {
        let store = UserDefaultsAgentConversationStore(defaults: makeChannel("title"))
        let viewModel = makeViewModel(store: store, settingsDefaults: makeChannel("settings-title"))

        await viewModel.send("Remove all filler words from the transcript please")

        #expect(
            viewModel.conversations.first?.title
                == String("Remove all filler words from the transcript ple".prefix(40))
        )
    }

    @Test func historyStillWorksWithoutAStore() async {
        let viewModel = AgentChatViewModel(
            editor: StubHistoryEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeChannel("settings-none"),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )

        await viewModel.send("Undo")
        viewModel.newChat()

        #expect(viewModel.conversations.count == 2)
        #expect(viewModel.messages.count == 1)
    }
}
