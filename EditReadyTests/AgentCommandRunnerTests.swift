import Foundation
import Testing
@testable import EditReady

@Suite("Editor view model perform")
@MainActor
struct EditorViewModelPerformTests {
    @Test func everyCommandIsDispatchedThroughPerform() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        defer { viewModel.tearDown() }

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
            _ = await viewModel.perform(command)
        }
    }

    @Test func inspectionCommandsReturnEditorDescriptions() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        defer { viewModel.tearDown() }

        #expect(await viewModel.perform(.inspectTimeline) == .answered(viewModel.timelineDescription()))
        #expect(await viewModel.perform(.inspectMedia) == .answered(viewModel.mediaDescription()))
        #expect(await viewModel.perform(.inspectTranscript) == .answered(viewModel.transcriptDescription()))
    }

    @Test func skippedOutcomesAreReturnedUnchanged() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        defer { viewModel.tearDown() }

        #expect(await viewModel.perform(.undo) == .skipped("Nothing to undo."))
    }
}
