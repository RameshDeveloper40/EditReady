import Foundation
import Testing
@testable import EditReady

@Suite("Transcript pauses")
struct TranscriptPauseTests {
    @Test func detectsGapsAboveThreshold() {
        let words = [
            TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "two", sourceRange: TimeRange(start: 1.2, duration: 0.8)),
            TranscriptWord(text: "three", sourceRange: TimeRange(start: 2.5, duration: 1))
        ]

        let pauses = DetectPausesUseCase().execute(words: words)

        #expect(pauses.count == 1)
        #expect(pauses.first?.range.start == 2.0)
        #expect(abs((pauses.first?.range.duration ?? 0) - 0.5) < 0.001)
        #expect(pauses.first?.followingWordID == words[2].id)
    }

    @Test func sortsWordsBeforeMeasuringGaps() {
        let late = TranscriptWord(text: "late", sourceRange: TimeRange(start: 3, duration: 1))
        let early = TranscriptWord(text: "early", sourceRange: TimeRange(start: 1, duration: 1))

        let pauses = DetectPausesUseCase().execute(words: [late, early])

        #expect(pauses.count == 1)
        #expect(pauses.first?.range.start == 2)
        #expect(pauses.first?.followingWordID == late.id)
    }

    @Test func emptyTranscriptHasNoPauses() {
        #expect(DetectPausesUseCase().execute(words: []).isEmpty)
    }
}

@Suite("Transcript speakers")
struct TranscriptSpeakerTests {
    @Test func assignsSpeakerOnlyToTargetWords() {
        let first = TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1))
        let second = TranscriptWord(text: "two", sourceRange: TimeRange(start: 1, duration: 1))

        let updated = AssignSpeakerUseCase().execute(
            words: [first, second],
            wordIDs: [second.id],
            speaker: "  Speaker 2  "
        )

        #expect(updated[0].speaker == nil)
        #expect(updated[1].speaker == "Speaker 2")
    }

    @Test func emptySpeakerLabelClearsAssignment() {
        let word = TranscriptWord(
            text: "one",
            sourceRange: TimeRange(start: 0, duration: 1),
            speaker: "Speaker 1"
        )

        let updated = AssignSpeakerUseCase().execute(words: [word], wordIDs: [word.id], speaker: "   ")

        #expect(updated.first?.speaker == nil)
    }

    @Test func groupsContiguousRunsAndSplitsOnSpeakerChange() {
        let words = [
            TranscriptWord(text: "a", sourceRange: TimeRange(start: 0, duration: 1), speaker: "Speaker 1"),
            TranscriptWord(text: "b", sourceRange: TimeRange(start: 1, duration: 1), speaker: "Speaker 1"),
            TranscriptWord(text: "c", sourceRange: TimeRange(start: 2, duration: 1), speaker: "Speaker 2"),
            TranscriptWord(text: "d", sourceRange: TimeRange(start: 3, duration: 1), speaker: "Speaker 2"),
            TranscriptWord(text: "e", sourceRange: TimeRange(start: 4, duration: 1), speaker: "Speaker 1")
        ]

        let runs = GroupSpeakersUseCase().execute(words: words)

        #expect(runs.count == 3)
        #expect(runs[0].speaker == "Speaker 1")
        #expect(runs[0].wordIDs.count == 2)
        #expect(runs[1].speaker == "Speaker 2")
        #expect(runs[2].speaker == "Speaker 1")
    }
}

@Suite("Audio track caption generation")
struct AudioTrackCaptionGenerationTests {
    @Test func captionsIncludeAudioTrackClips() {
        let videoAssetID = UUID()
        let audioAssetID = UUID()
        let timeline = Timeline(
            clips: [TimelineClip(assetID: videoAssetID, sourceRange: TimeRange(start: 0, duration: 2))],
            audioTracks: [
                [
                    TimelineAudioClip(
                        assetID: audioAssetID,
                        sourceRange: TimeRange(start: 0, duration: 2),
                        timelineStart: 5
                    )
                ]
            ]
        )
        let transcripts: [UUID: [TranscriptWord]] = [
            videoAssetID: [TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))],
            audioAssetID: [TranscriptWord(text: "music", sourceRange: TimeRange(start: 0, duration: 1))]
        ]

        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)

        #expect(cues.count == 2)
        #expect(cues[0].range.start == 0)
        #expect(cues[0].sourceAssetID == videoAssetID)
        #expect(cues[1].range.start == 5)
        #expect(cues[1].sourceAssetID == audioAssetID)
    }

    @Test func videoCaptionsAreUnchanged() {
        let assetID = UUID()
        let timeline = Timeline(
            clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 2))]
        )
        let transcripts: [UUID: [TranscriptWord]] = [
            assetID: [TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))]
        ]

        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)

        #expect(cues == [CaptionCue(text: "hello", range: TimeRange(start: 0, duration: 1), sourceAssetID: assetID)])
    }
}

@Suite("Transcript editing flow")
@MainActor
struct TranscriptEditingFlowTests {
    private func makeViewModel(harness: TestHarness, asset: MediaAsset) async -> EditorViewModel {
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "two", sourceRange: TimeRange(start: 1.5, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        return viewModel
    }

    @Test func removingPauseCutsTimelineAndUndoRestores() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness: harness, asset: MediaAsset(name: "A", duration: 10, kind: .video))
        let pause = try? #require(viewModel.transcriptPauses.first)
        let wordsBefore = viewModel.transcriptWords

        await viewModel.removePause(try! #require(pause))

        #expect(abs(viewModel.timeline.videoDuration - 9.5) < 0.001)
        #expect(viewModel.transcriptWords == wordsBefore)

        await viewModel.undo()

        #expect(abs(viewModel.timeline.videoDuration - 10) < 0.001)
        viewModel.tearDown()
    }

    @Test func wordAndPauseActionsRequireTimelineClips() async throws {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "two", sourceRange: TimeRange(start: 1.5, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        let wordID = try #require(viewModel.transcriptWords.first?.id)
        let pause = try #require(viewModel.transcriptPauses.first)

        #expect(!viewModel.canSeek(toWordID: wordID))
        #expect(!viewModel.canSeek(toWordID: UUID()))
        #expect(!viewModel.canRemovePause(pause))

        await viewModel.addAssetToTimeline(asset)

        #expect(viewModel.canSeek(toWordID: wordID))
        #expect(viewModel.canRemovePause(pause))
        viewModel.tearDown()
    }

    @Test func assigningSpeakerUpdatesTranscriptWords() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness: harness, asset: MediaAsset(name: "A", duration: 10, kind: .video))
        let secondWordID = try? #require(viewModel.transcriptWords.last?.id)

        await viewModel.assignSpeaker("Speaker 2", toWordIDs: [try! #require(secondWordID)])

        #expect(viewModel.transcriptWords.first?.speaker == nil)
        #expect(viewModel.transcriptWords.last?.speaker == "Speaker 2")
        viewModel.tearDown()
    }

    @Test func transcriptAndSpeakersSurviveRelaunch() async throws {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        let firstViewModel = await makeViewModel(harness: harness, asset: asset)
        let secondWordID = try #require(firstViewModel.transcriptWords.last?.id)
        await firstViewModel.assignSpeaker("Speaker 2", toWordIDs: [secondWordID])

        let secondViewModel = harness.makeViewModel()
        await secondViewModel.load()

        #expect(secondViewModel.transcripts[asset.id]?.count == 2)
        #expect(secondViewModel.transcripts[asset.id]?.last?.speaker == "Speaker 2")
        #expect(secondViewModel.captionCues.count == 1)
        firstViewModel.tearDown()
        secondViewModel.tearDown()
    }

    @Test func removingMediaDeletesItsTranscript() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        #expect(harness.transcriptRepository.transcripts[asset.id] != nil)

        await viewModel.removeAsset(asset)

        #expect(harness.transcriptRepository.transcripts[asset.id] == nil)
        viewModel.tearDown()
    }
}
