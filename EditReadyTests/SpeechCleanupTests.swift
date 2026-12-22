import Foundation
import Testing
@testable import EditReady

private func word(_ text: String, start: Double, duration: Double = 0.5) -> TranscriptWord {
    TranscriptWord(text: text, sourceRange: TimeRange(start: start, duration: duration))
}

@Suite("Speech cleanup plan")
struct SpeechCleanupPlanTests {
    @Test func planListsFillerWords() {
        let plan = PlanSpeechCleanupUseCase().execute(words: [
            word("um", start: 0),
            word("hello", start: 1),
            word("uh", start: 2)
        ])

        #expect(plan.items(of: .filler).count == 2)
        #expect(plan.items(of: .filler).map(\.label) == ["\"um\"", "\"uh\""])
    }

    @Test func planFindsLongPauses() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [
                word("hello", start: 0, duration: 0.5),
                word("world", start: 3, duration: 0.5)
            ],
            pacing: .natural
        )

        let pause = plan.items(of: .pause).first
        #expect(pause?.range.start == 0.75)
        #expect(pause?.range.duration == 2.25)
        #expect(pause?.label == "2.5s silence")
    }

    @Test func planIncludesLeadingAndTrailingSilence() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [word("hello", start: 2), word("there", start: 3)],
            assetDuration: 10
        )

        let pauses = plan.items(of: .pause)
        #expect(pauses.contains { $0.range.start == 0 })
        #expect(pauses.contains { $0.range.end == 10 })
    }

    @Test func planOmitsEdgeSilenceWithinKeptPause() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [word("hello", start: 0.1, duration: 9.4)],
            assetDuration: 10
        )

        #expect(plan.items(of: .pause).isEmpty)
    }

    @Test func tighterPacingCutsMoreOfThePause() {
        let words = [
            word("hello", start: 0, duration: 0.5),
            word("world", start: 3, duration: 0.5)
        ]

        let natural = PlanSpeechCleanupUseCase().execute(words: words, pacing: .natural)
        let tight = PlanSpeechCleanupUseCase().execute(words: words, pacing: .tight)

        #expect((tight.items(of: .pause).first?.range.duration ?? 0)
            > (natural.items(of: .pause).first?.range.duration ?? 0))
    }

    @Test func planIgnoresShortGaps() {
        let plan = PlanSpeechCleanupUseCase().execute(words: [
            word("hello", start: 0, duration: 0.5),
            word("world", start: 0.7, duration: 0.5)
        ])

        #expect(plan.items(of: .pause).isEmpty)
    }

    @Test func relaxedPacingIgnoresHalfSecondGaps() {
        let words = [
            word("hello", start: 0, duration: 0.5),
            word("world", start: 1.0, duration: 0.5)
        ]

        #expect(PlanSpeechCleanupUseCase().execute(words: words, pacing: .natural).items(of: .pause).count == 1)
        #expect(PlanSpeechCleanupUseCase().execute(words: words, pacing: .relaxed).items(of: .pause).isEmpty)
    }

    @Test func detectsTrailingSilenceFromPeaks() {
        let ranges = DetectSilentRangesUseCase().execute(
            peaks: [0.5, 0, 0, 0, 0, 0, 0, 0, 0],
            bucketDuration: 0.1
        )

        #expect(ranges.count == 1)
        #expect(abs((ranges.first?.duration ?? 0) - 0.5) < 0.001)
    }

    @Test func planSavedDurationSumsItems() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [word("um", start: 1), word("hello", start: 3)],
            silentRanges: [TimeRange(start: 5, duration: 1)]
        )

        #expect(plan.savedDuration > 0)
        #expect(abs(plan.savedDuration - plan.items.reduce(0) { $0 + $1.range.duration }) < 0.001)
    }

    @Test func cleanupKindsAndPacingExposeStableIdentity() {
        #expect(SpeechCleanupKind.allCases.map(\.id) == SpeechCleanupKind.allCases.map(\.rawValue))
        #expect(SpeechPacing.allCases.map(\.id) == SpeechPacing.allCases.map(\.rawValue))
        #expect(SpeechPacing.allCases.map(\.title) == ["Natural", "Tight", "Relaxed"])
    }

    @Test func detectsSilentRangesFromPeaks() {
        let ranges = DetectSilentRangesUseCase().execute(
            peaks: [0.5, 0, 0, 0, 0, 0, 0, 0, 0, 0.5],
            bucketDuration: 0.1
        )

        #expect(ranges.count == 1)
        #expect(abs((ranges.first?.start ?? 0) - 0.25) < 0.001)
        #expect(abs((ranges.first?.duration ?? 0) - 0.5) < 0.001)
    }

    @Test func ignoresShortSilencesFromPeaks() {
        let ranges = DetectSilentRangesUseCase().execute(
            peaks: [0.5, 0, 0, 0, 0.5],
            bucketDuration: 0.1
        )

        #expect(ranges.isEmpty)
    }

    @Test func planIncludesAudioSilentRanges() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [word("hello", start: 0, duration: 0.5)],
            silentRanges: [TimeRange(start: 2, duration: 1)]
        )

        #expect(plan.items(of: .pause).map(\.label) == ["1.0s audio silence"])
    }

    @Test func audioSilentRangeIsTrimmedAroundExistingCuts() {
        let plan = PlanSpeechCleanupUseCase().execute(
            words: [word("um", start: 0.4)],
            silentRanges: [TimeRange(start: 0, duration: 2)]
        )

        let pauses = plan.items(of: .pause).filter { $0.label.hasSuffix("audio silence") }
        #expect(pauses.count == 2)
        #expect(pauses.map(\.range.start).sorted() == [0, 0.9])
    }

    @Test func planFindsRetakes() {
        let words = [
            word("so", start: 0),
            word("today", start: 1),
            word("we", start: 2),
            word("so", start: 3),
            word("today", start: 4),
            word("we", start: 5),
            word("edit", start: 6)
        ]

        let plan = PlanSpeechCleanupUseCase().execute(words: words)

        let retake = plan.items(of: .retake).first
        #expect(retake?.range.start == 0)
        #expect(retake?.range.end == 3)
        #expect(retake?.wordIDs == [words[0].id, words[1].id, words[2].id])
        #expect(retake?.label == "Retake: \"so today we\"")
    }

    @Test func planHasNoRetakeForDistinctSpeech() {
        let plan = PlanSpeechCleanupUseCase().execute(words: [
            word("the", start: 0),
            word("quick", start: 1),
            word("brown", start: 2),
            word("fox", start: 3),
            word("jumps", start: 4),
            word("over", start: 5)
        ])

        #expect(plan.items(of: .retake).isEmpty)
    }

    @Test func planDropsOverlappingItems() {
        let plan = PlanSpeechCleanupUseCase().execute(words: [
            word("um", start: 0, duration: 1),
            word("so", start: 1, duration: 1),
            word("today", start: 2, duration: 1),
            word("um", start: 3, duration: 1),
            word("so", start: 4, duration: 1),
            word("today", start: 5, duration: 1)
        ])

        #expect(plan.items.count == 2)
        #expect(plan.items.first?.kind == .retake)
        #expect(plan.items.last?.kind == .filler)
    }
}

@Suite("Speech cleanup editor flow")
@MainActor
struct SpeechCleanupEditorFlowTests {
    private func makeTranscribedViewModel(harness: TestHarness) async -> EditorViewModel {
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 10, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 10)
                )
            ]
        )
        harness.transcriptionService.words = [
            word("um", start: 1),
            word("hello", start: 2),
            word("there", start: 3),
            word("um", start: 6)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(harness.mediaLibrary.assets[0])
        return viewModel
    }

    @Test func applyCutsTimelineAndUndoRestoresOriginal() async {
        let harness = TestHarness()
        let viewModel = await makeTranscribedViewModel(harness: harness)
        let originalTimeline = viewModel.timeline
        let plan = viewModel.prepareSpeechCleanup()
        #expect(plan?.items.isEmpty == false)

        let outcome = await viewModel.applySpeechCleanup(itemIDs: Set(plan?.items.map(\.id) ?? []))

        #expect(outcome == .performed)
        #expect(viewModel.timeline.duration < originalTimeline.duration)
        #expect(viewModel.timeline.clips.allSatisfy { $0.sourceRange.duration <= 10 })
        #expect(viewModel.transcriptWords.count == 2)
        #expect(viewModel.pendingSpeechCleanupPlan == nil)

        await viewModel.undo()

        #expect(viewModel.timeline == originalTimeline)
        viewModel.tearDown()
    }

    @Test func applyWithNothingOnTimelineIsSkippedAsNotice() async {
        let harness = TestHarness()
        let viewModel = await makeTranscribedViewModel(harness: harness)
        let plan = viewModel.prepareSpeechCleanup()
        #expect(plan?.items.isEmpty == false)
        viewModel.editTimeline { $0 = .empty }

        let outcome = await viewModel.applySpeechCleanup(itemIDs: Set(plan?.items.map(\.id) ?? []))

        #expect(outcome == .skipped("Nothing to clean on the timeline for this transcript."))
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.noticeMessage == "Nothing to clean on the timeline for this transcript.")
        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        viewModel.clearNotice()
        #expect(viewModel.noticeMessage == nil)
        viewModel.tearDown()
    }

    @Test func applyRemovesOnlyWordsActuallyCut() async {
        let harness = TestHarness()
        let viewModel = await makeTranscribedViewModel(harness: harness)
        viewModel.editTimeline {
            $0 = Timeline(
                clips: [
                    TimelineClip(
                        assetID: harness.mediaLibrary.assets[0].id,
                        sourceRange: TimeRange(start: 0, duration: 2.2)
                    )
                ]
            )
        }
        let plan = viewModel.prepareSpeechCleanup()

        let outcome = await viewModel.applySpeechCleanup(itemIDs: Set(plan?.items.map(\.id) ?? []))

        #expect(outcome == .performed)
        #expect(viewModel.transcriptWords.count == 3)
        #expect(viewModel.transcriptWords.contains { $0.sourceRange.start >= 5 })
        viewModel.tearDown()
    }

    @Test func cleanupTargetsLoadedTranscriptWithoutSelection() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [
            MediaAsset(name: "A", duration: 10, kind: .video),
            MediaAsset(name: "B", duration: 10, kind: .video)
        ]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 10)
                )
            ]
        )
        harness.transcriptRepository.transcripts = [
            harness.mediaLibrary.assets[0].id: [word("um", start: 1), word("hello", start: 2)]
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let outcome = await viewModel.removeFillerWordsFromTranscript()

        #expect(outcome == .performed)
        #expect(viewModel.transcriptAssetID == harness.mediaLibrary.assets[0].id)
        viewModel.tearDown()
    }

    @Test func audioSilenceIsPlannedAndCut() async {
        let harness = TestHarness()
        harness.waveformService.peaks = [0.5, 0, 0, 0, 0, 0, 0, 0, 0, 0.5]
        let viewModel = await makeTranscribedViewModel(harness: harness)
        let originalDuration = viewModel.timeline.duration

        let plan = viewModel.prepareSpeechCleanup()
        #expect(plan?.items.contains { $0.label.hasSuffix("audio silence") } == true)

        let outcome = await viewModel.applySpeechCleanup(itemIDs: Set(plan?.items.map(\.id) ?? []))

        #expect(outcome == .performed)
        #expect(viewModel.timeline.duration < originalDuration)
        viewModel.tearDown()
    }

    @Test func applyWithNoSelectionIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeTranscribedViewModel(harness: harness)
        _ = viewModel.prepareSpeechCleanup()

        let outcome = await viewModel.applySpeechCleanup(itemIDs: [])

        #expect(outcome == .skipped("Select at least one item to clean."))
        viewModel.tearDown()
    }

    @Test func prepareWithoutTranscriptReturnsNil() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let plan = viewModel.prepareSpeechCleanup()

        #expect(plan == nil)
        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        viewModel.tearDown()
    }

    @Test func cancelClearsPendingPlan() async {
        let harness = TestHarness()
        let viewModel = await makeTranscribedViewModel(harness: harness)
        _ = viewModel.prepareSpeechCleanup()

        viewModel.cancelSpeechCleanup()

        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        viewModel.tearDown()
    }
}
