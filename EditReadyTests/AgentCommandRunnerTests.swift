import Foundation
import Testing
@testable import EditReady

@MainActor
private final class SkippingAgentEditorActions: AgentEditorActions {
    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { .skipped("No filler words.") }
    func splitAtPlayhead() async -> AgentActionOutcome { .performed }
    func deleteSelectedClip() async -> AgentActionOutcome { .performed }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { .performed }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome { .performed }
    func undo() async -> AgentActionOutcome { .performed }
    func redo() async -> AgentActionOutcome { .performed }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { .performed }
    func transcribeSelectedAsset() async -> AgentActionOutcome { .performed }
}

@Suite("Agent command runner")
@MainActor
struct AgentCommandRunnerTests {
    @Test func everyCommandIsDispatchedToTheEditor() async {
        let editor = StubMCPEditorActions()
        let commands: [AgentCommand] = [
            .removeFillerWords, .splitAtPlayhead, .deleteSelectedClip,
            .moveSelectedClipLeft, .moveSelectedClipRight,
            .trimSelectedLeading(seconds: 2), .trimSelectedTrailing(seconds: 3),
            .undo, .redo, .showCaptions, .hideCaptions, .transcribeSelectedAsset,
            .inspectTimeline, .inspectMedia, .inspectTranscript,
            .seekPlayhead(seconds: 1), .splitAtTime(seconds: 2),
            .addTitle(text: "T"), .selectClip(index: 1),
            .addClip(named: "C"), .addAudio(named: "A"),
            .setTitleText(text: "X"), .setTitleColor(color: .red), .setTitleStyle(style: .lowerThird),
            .setClipExposure(value: 0.5), .setClipContrast(value: 1.2),
            .setClipSaturation(value: 0.8), .setClipTemperature(value: 25),
            .resetClipColor, .markIn, .markOut, .clearRange,
            .selectAudioClip(track: 1, index: 2), .moveSelectedAudioClip(seconds: -1.5),
            .trimSelectedAudioClip(edge: .trailing, seconds: 2),
            .createAudioTrack, .deleteAudioTrack(index: 2), .detectScenes,
            .matchColorToClip(index: 2), .cleanUpSpeech(kind: .pause, pacing: .natural),
            .selectMedia(index: 1), .removeMedia(named: "Old"), .deleteWord(text: "um")
        ]

        for command in commands {
            _ = await AgentCommandRunner.run(command, on: editor)
        }

        #expect(editor.executedCommands == [
            "fillers", "split", "delete", "moveLeft", "moveRight",
            "trim-leading-2.0", "trim-trailing--3.0",
            "undo", "redo", "captionsOn", "captionsOff", "transcribe",
            "seek-1.0", "splitAt-2.0", "title-T", "select-1", "clip-C", "audio-A",
            "titleText-X", "titleColor-red", "titleStyle-lowerThird",
            "exposure-0.5", "contrast-1.2", "saturation-0.8", "temperature-25.0",
            "resetColor", "markIn", "markOut", "clearRange",
            "selectAudio-1-2", "moveAudio--1.5", "trimAudio-trailing-2.0",
            "createAudioTrack", "deleteAudioTrack-2", "detectScenes", "matchColor-2",
            "cleanup-pause-natural", "selectMedia-1", "removeMedia-Old", "deleteWord-um"
        ])
    }

    @Test func inspectionCommandsReturnTheEditorDescriptions() async {
        let editor = StubMCPEditorActions()

        #expect(await AgentCommandRunner.run(.inspectTimeline, on: editor) == .answered("Timeline: stub."))
        #expect(await AgentCommandRunner.run(.inspectMedia, on: editor) == .answered("Media pool: stub."))
        #expect(await AgentCommandRunner.run(.inspectTranscript, on: editor) == .answered("Transcript: stub."))
    }

    @Test func skippedOutcomesAreReturnedUnchanged() async {
        let actions = SkippingAgentEditorActions()

        let outcome = await AgentCommandRunner.run(.removeFillerWords, on: actions)

        #expect(outcome == .skipped("No filler words."))
    }
}
