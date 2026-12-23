import Foundation
import Testing
@testable import EditReady

private func cleanupWord(_ text: String, start: Double, duration: Double = 0.5) -> TranscriptWord {
    TranscriptWord(text: text, sourceRange: TimeRange(start: start, duration: duration))
}

@Suite("Speech cleanup edge cases")
@MainActor
struct SpeechCleanupEdgeCaseTests {
    private func makeLoadedViewModel(_ harness: TestHarness) async -> EditorViewModel {
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func preparingWithoutWordsPresentsATranscribeNotice() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = []
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.transcribe(asset)

        let plan = viewModel.prepareSpeechCleanup()

        #expect(plan == nil)
        #expect(viewModel.noticeMessage == "Transcribe media first.")
        viewModel.tearDown()
    }

    @Test func preparingWithNothingToCleanPresentsANotice() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [cleanupWord("hello", start: 0, duration: 5)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.transcribe(asset)

        let plan = viewModel.prepareSpeechCleanup()

        #expect(plan == nil)
        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        #expect(viewModel.noticeMessage == "No filler words, long pauses or retakes found.")
        viewModel.tearDown()
    }

    @Test func applyingWithoutAPendingPlanIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.applySpeechCleanup(itemIDs: [UUID()])

        #expect(outcome == .skipped("Nothing to clean."))
        viewModel.tearDown()
    }

    @Test func cleaningWithoutATargetIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.cleanUpSpeech(kind: nil, pacing: .natural)

        #expect(outcome == .skipped("Select a media item first."))
        viewModel.tearDown()
    }

    @Test func deletingAWordValidatesItsInput() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        #expect(await viewModel.deleteWordMatching(text: "  ") == .skipped("The word is empty."))
        #expect(await viewModel.deleteWordMatching(text: "um") == .skipped("Transcribe media first."))
        viewModel.tearDown()
    }

    @Test func deletingAWordWithoutATranscriptTargetDoesNothing() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.deleteWord(UUID())

        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.transcriptWords.isEmpty)
        viewModel.tearDown()
    }

    @Test func cleanupTranscribesTheSelectedClipAsset() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptionService.words = [
            cleanupWord("um", start: 1),
            cleanupWord("hello", start: 2)
        ]
        let viewModel = await makeLoadedViewModel(harness)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        let outcome = await viewModel.cleanUpSpeech(kind: .filler, pacing: .natural)

        #expect(outcome == .performed)
        #expect(viewModel.transcriptAssetID == asset.id)
        viewModel.tearDown()
    }

    @Test func cleanupUsesTheOnlyAssetWithoutSelection() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptionService.words = [
            cleanupWord("um", start: 1),
            cleanupWord("hello", start: 2)
        ]
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.cleanUpSpeech(kind: .filler, pacing: .natural)

        #expect(outcome == .performed)
        #expect(viewModel.transcriptAssetID == asset.id)
        viewModel.tearDown()
    }

    @Test func cleanupPrefersTheTimelineAssetWhenSeveralHaveTranscripts() async {
        let harness = TestHarness()
        let onTimeline = MediaAsset(name: "On Timeline", duration: 10, kind: .video)
        let elsewhere = MediaAsset(name: "Elsewhere", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [onTimeline, elsewhere]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: onTimeline.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptRepository.transcripts = [
            onTimeline.id: [cleanupWord("um", start: 1), cleanupWord("hello", start: 2)],
            elsewhere.id: [cleanupWord("um", start: 1), cleanupWord("hello", start: 2)]
        ]
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.removeFillerWordsFromTranscript()

        #expect(outcome == .performed)
        #expect(viewModel.transcriptAssetID == onTimeline.id)
        viewModel.tearDown()
    }

    @Test func cleaningWithNothingToCleanIsSkipped() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [cleanupWord("hello", start: 0, duration: 5)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.transcribe(asset)

        let outcome = await viewModel.cleanUpSpeech(kind: nil, pacing: .natural)

        #expect(outcome == .skipped("No filler words, long pauses or retakes found."))
        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        #expect(viewModel.noticeMessage == "No filler words, long pauses or retakes found.")
        viewModel.tearDown()
    }
}
