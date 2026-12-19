import Foundation
import Testing
@testable import EditReady

@MainActor
private final class StubAgentEditorActions: AgentEditorActions {
    var executedCommands: [String] = []

    func removeFillerWordsFromTranscript() async { executedCommands.append("fillers") }
    func splitAtPlayhead() async { executedCommands.append("split") }
    func deleteSelectedClip() async { executedCommands.append("delete") }

    func moveSelectedClip(offset: Int) async {
        executedCommands.append(offset < 0 ? "moveLeft" : "moveRight")
    }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async {
        executedCommands.append("trim-\(edge)-\(seconds)")
    }

    func undo() async { executedCommands.append("undo") }
    func redo() async { executedCommands.append("redo") }

    func setCaptionsVisible(_ visible: Bool) {
        executedCommands.append(visible ? "captionsOn" : "captionsOff")
    }

    func transcribeSelectedAsset() async { executedCommands.append("transcribe") }
}

@Suite("Agent command interpretation")
struct AgentCommandInterpreterTests {
    private let interpreter = InterpretAgentCommandUseCase()

    @Test func parsesFillerCleanup() throws {
        #expect(try interpreter.execute(prompt: "Remove all filler words").commands == [.removeFillerWords])
    }

    @Test func parsesSplit() throws {
        #expect(try interpreter.execute(prompt: "Split at playhead").commands == [.splitAtPlayhead])
    }

    @Test func parsesDeleteClip() throws {
        #expect(try interpreter.execute(prompt: "Delete this clip").commands == [.deleteSelectedClip])
    }

    @Test func parsesClipMoves() throws {
        #expect(try interpreter.execute(prompt: "Move clip left").commands == [.moveSelectedClipLeft])
        #expect(try interpreter.execute(prompt: "Move clip right").commands == [.moveSelectedClipRight])
    }

    @Test func parsesTrimFromEnd() throws {
        #expect(
            try interpreter.execute(prompt: "Trim 2.5 seconds from the end").commands
                == [.trimSelectedTrailing(seconds: 2.5)]
        )
    }

    @Test func parsesTrimFromStart() throws {
        #expect(
            try interpreter.execute(prompt: "Trim 3s from the start").commands
                == [.trimSelectedLeading(seconds: 3)]
        )
    }

    @Test func parsesCaptionVisibility() throws {
        #expect(try interpreter.execute(prompt: "Captions on").commands == [.showCaptions])
        #expect(try interpreter.execute(prompt: "Hide captions").commands == [.hideCaptions])
    }

    @Test func parsesUndoRedoAndTranscribe() throws {
        #expect(try interpreter.execute(prompt: "Undo").commands == [.undo])
        #expect(try interpreter.execute(prompt: "Redo").commands == [.redo])
        #expect(try interpreter.execute(prompt: "Transcribe the clip").commands == [.transcribeSelectedAsset])
    }

    @Test func parsesMultipleCommands() throws {
        #expect(
            try interpreter.execute(prompt: "Undo and turn captions off").commands
                == [.undo, .hideCaptions]
        )
    }

    @Test func rejectsUnknownPrompt() {
        #expect(throws: UnsupportedAgentRequest.self) {
            try interpreter.execute(prompt: "Make it cinematic")
        }
    }
}

@Suite("Agent chat")
@MainActor
struct AgentChatViewModelTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AgentChatTests.\(UUID().uuidString)")!
    }

    @Test func autoApplyExecutesCommands() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, defaults: makeDefaults())
        await viewModel.send("Split at playhead")
        #expect(actions.executedCommands == ["split"])
        #expect(viewModel.messages.last?.role == .assistant)
    }

    @Test func manualModeProposesUntilApplied() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, defaults: makeDefaults())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Undo")
        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.pendingPlan != nil)
        await viewModel.applyPendingPlan()
        #expect(actions.executedCommands == ["undo"])
        #expect(viewModel.pendingPlan == nil)
    }

    @Test func discardingProposalDoesNotExecute() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, defaults: makeDefaults())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Redo")
        viewModel.discardPendingPlan()
        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.pendingPlan == nil)
    }

    @Test func unsupportedPromptAddsErrorMessage() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), defaults: makeDefaults())
        await viewModel.send("Make it cinematic")
        #expect(viewModel.messages.last?.role == .error)
    }

    @Test func settingsPersistAcrossInstances() {
        let defaults = makeDefaults()
        let first = AgentChatViewModel(editor: StubAgentEditorActions(), defaults: defaults)
        first.settings.autoApplyEdits = false
        first.settings.detailedReplies = true
        let second = AgentChatViewModel(editor: StubAgentEditorActions(), defaults: defaults)
        #expect(second.settings == AgentSettings(autoApplyEdits: false, detailedReplies: true))
    }

    @Test func detailedRepliesAddsExplanation() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), defaults: makeDefaults())
        viewModel.settings.detailedReplies = true
        await viewModel.send("Move clip right")
        #expect(viewModel.messages.last?.text.contains("normal edit") == true)
    }

    @Test func sendIgnoresBlankPrompt() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), defaults: makeDefaults())
        let initialCount = viewModel.messages.count
        await viewModel.send("   ")
        #expect(viewModel.messages.count == initialCount)
    }

    @Test func sendUsesPromptField() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, defaults: makeDefaults())
        viewModel.prompt = "Undo"
        await viewModel.send()
        #expect(actions.executedCommands == ["undo"])
    }

    @Test func executesEveryCommandKind() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, defaults: makeDefaults())
        await viewModel.send(
            "remove filler words, split at playhead, delete clip, move clip left, "
                + "trim 2 seconds, captions off, transcribe, redo"
        )
        #expect(
            actions.executedCommands.joined(separator: ",")
                == "fillers,split,delete,moveLeft,redo,transcribe,captionsOff,trim-trailing--2.0"
        )
    }
}
