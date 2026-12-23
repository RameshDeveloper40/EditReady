import Foundation
import Testing
@testable import EditReady

@MainActor
private final class ReportAgentEditorActions: AgentEditorActions {
    var executedCommands: [String] = []
    var skippedReasons: [String: String] = [:]

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        if let reason = skippedReasons[name] { return .skipped(reason) }
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }
    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }
    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record(offset < 0 ? "moveLeft" : "moveRight") }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome { record("trim") }
    func undo() async -> AgentActionOutcome { record("undo") }
    func redo() async -> AgentActionOutcome { record("redo") }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record(visible ? "captionsOn" : "captionsOff") }
    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return await removeFillerWordsFromTranscript()
        case .splitAtPlayhead: return await splitAtPlayhead()
        case .deleteSelectedClip: return await deleteSelectedClip()
        case .moveSelectedClipLeft: return await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight: return await moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds): return await trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds): return await trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo: return await undo()
        case .redo: return await redo()
        case .showCaptions: return setCaptionsVisible(true)
        case .hideCaptions: return setCaptionsVisible(false)
        case .transcribeSelectedAsset: return await transcribeSelectedAsset()
        case .inspectTimeline: return .answered("Timeline: report stub.")
        case .inspectMedia: return .answered("Media pool: report stub.")
        case .inspectTranscript: return .answered("Transcript: report stub.")
        default: return .skipped("Not stubbed.")
        }
    }
}

@Suite("Agent action report")
@MainActor
struct AgentActionReportTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AgentActionReportTests.\(UUID().uuidString)")!
    }

    private func makeViewModel(
        actions: ReportAgentEditorActions,
        plan: AgentPlan
    ) -> AgentChatViewModel {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(outcome: .plan(plan))
        return AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
    }

    @Test func allSkippedPlanReportsNothingChanged() async {
        let actions = ReportAgentEditorActions()
        actions.skippedReasons = ["undo": "Nothing to undo.", "redo": "Nothing to redo."]
        let plan = AgentPlan(commands: [.undo, .redo], summary: "Undid. Redid.")
        let viewModel = makeViewModel(actions: actions, plan: plan)

        await viewModel.send("undo and redo")

        #expect(viewModel.messages.last?.text == "Nothing changed. Nothing to undo. Nothing to redo.")
    }

    @Test func mixedPlanReportsPerformedAndNotDone() async {
        let actions = ReportAgentEditorActions()
        actions.skippedReasons = ["split": "Nothing to split at the playhead."]
        let plan = AgentPlan(commands: [.splitAtPlayhead, .showCaptions], summary: "Split. Captions.")
        let viewModel = makeViewModel(actions: actions, plan: plan)

        await viewModel.send("split and captions on")

        #expect(viewModel.messages.last?.text == "Turned captions on. Not done: Nothing to split at the playhead.")
    }

    @Test func realEditorSkipsSplitOnEmptyTimeline() async {
        let viewModel = TestHarness().makeViewModel()
        await viewModel.load()

        let outcome = await viewModel.splitAtPlayhead()

        #expect(outcome == .skipped("Nothing to split at the playhead."))
        #expect(!viewModel.canUndo)
        viewModel.tearDown()
    }

    @Test func realEditorSkipsUndoWithoutHistory() async {
        let viewModel = TestHarness().makeViewModel()
        await viewModel.load()

        let outcome = await viewModel.undo()

        #expect(outcome == .skipped("Nothing to undo."))
        viewModel.tearDown()
    }

    @Test func realEditorSkipsMoveAtTimelineEdge() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 1, kind: .video))
        viewModel.selectedClipID = viewModel.timeline.clips[0].id

        let moveRight = await viewModel.moveSelectedClip(offset: 1)
        let moveLeft = await viewModel.moveSelectedClip(offset: -1)

        #expect(moveRight == .skipped("The selected clip is already last."))
        #expect(moveLeft == .skipped("The selected clip is already first."))
        viewModel.tearDown()
    }

    @Test func realEditorReportsTrimOutcome() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 1, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        viewModel.selectedClipID = viewModel.timeline.clips[0].id

        let noChange = await viewModel.trimSelectedClip(edge: .trailing, by: 5)
        let trimmed = await viewModel.trimSelectedClip(edge: .trailing, by: -0.2)

        #expect(noChange == .skipped("The selected clip cannot be trimmed further in that direction."))
        #expect(trimmed == .performed)
        #expect(abs(viewModel.timeline.clips[0].duration - 0.8) < 0.001)
        viewModel.tearDown()
    }

    @Test func realEditorSeeksSplitsAndSelects() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)

        let selected = viewModel.selectClip(at: 1)
        let seek = viewModel.seekPlayhead(seconds: 2)
        let split = await viewModel.splitAt(seconds: 2)
        let badSeek = viewModel.seekPlayhead(seconds: 99)
        let badIndex = viewModel.selectClip(at: 5)

        #expect(selected == .performed)
        #expect(seek == .performed)
        #expect(split == .performed)
        #expect(viewModel.timeline.clips.count == 2)
        #expect(abs(viewModel.timeline.clips[0].duration - 2) < 0.001)
        #expect(badSeek == .skipped("The playhead can only move between 0s and 4.0s."))
        #expect(badIndex == .skipped("There is no clip at position 5."))
        viewModel.tearDown()
    }

    @Test func realEditorAddsMediaByName() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Beach B-roll", duration: 2, kind: .video)
        let music = MediaAsset(name: "Music bed", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [video, music]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 1)

        let clipOutcome = await viewModel.addClip(named: "beach")
        let audioOutcome = await viewModel.addAudio(named: "music")
        let missingOutcome = await viewModel.addAudio(named: "nope")

        #expect(clipOutcome == .performed)
        #expect(viewModel.timeline.clips.count == 3)
        #expect(viewModel.timeline.clips[1].assetID == video.id)
        #expect(audioOutcome == .performed)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(missingOutcome == .skipped("No media named \"nope\" in the project."))
        viewModel.tearDown()
    }

    @Test func additionsPastVideoEndAreSkipped() async {
        let harness = TestHarness()
        let music = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [music]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        await viewModel.addTitle(style: .title)
        viewModel.seek(to: viewModel.timeline.duration)

        let title = await viewModel.addTitle(text: "Outside")
        let audio = await viewModel.addAudio(named: "Music")

        #expect(title == .skipped("The playhead is past the end of the video."))
        #expect(audio == .skipped("The playhead is past the end of the video."))
        viewModel.tearDown()
    }

    @Test func addedOverlaysAreClampedToVideoExtent() async {
        let harness = TestHarness()
        let music = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [music]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 3)

        _ = await viewModel.addTitle(text: "Inside")
        _ = await viewModel.addAudio(named: "Music")

        let titleEnd = viewModel.timeline.titles.map(\.timelineRange.end).max() ?? 0
        let audioEnd = viewModel.timeline.audioTracks.flatMap { $0 }.map(\.timelineRange.end).max() ?? 0
        #expect(titleEnd <= 4)
        #expect(audioEnd <= 4)
        viewModel.tearDown()
    }

    @Test func realEditorEditsLatestTitle() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let noTitle = await viewModel.setTitleColor(named: .red)
        await viewModel.addTitle(text: "Ramesh gadagoju")
        let color = await viewModel.setTitleColor(named: .red)
        let text = await viewModel.setTitleText(text: "Edited")
        let style = await viewModel.setTitleStyle(style: .lowerThird)

        let title = viewModel.timeline.titles.first
        #expect(noTitle == .skipped("There is no title to edit."))
        #expect(color == .performed)
        #expect(title?.textColor == TitleColor.red.rgba)
        #expect(text == .performed)
        #expect(style == .performed)
        #expect(viewModel.timeline.titles.first?.headline == "Edited")
        #expect(viewModel.timeline.titles.first?.style == .lowerThird)
        viewModel.tearDown()
    }

    @Test func titleTextValidationIsReported() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let missingTitleText = await viewModel.setTitleText(text: "Hello")
        let missingTitleStyle = await viewModel.setTitleStyle(style: .title)
        await viewModel.addTitle(text: "Title")
        let emptyText = await viewModel.setTitleText(text: "   ")

        #expect(missingTitleText == .skipped("There is no title to edit."))
        #expect(missingTitleStyle == .skipped("There is no title to edit."))
        #expect(emptyText == .skipped("The title text is empty."))
        viewModel.tearDown()
    }

    @Test func realEditorAdjustsAndResetsClipColor() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))

        let unselected = await viewModel.setClipExposure(value: 0.5)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)
        let exposure = await viewModel.setClipExposure(value: 0.5)
        let temperature = await viewModel.setClipTemperature(value: 30)
        let reset = await viewModel.resetClipColor()

        #expect(unselected == .skipped("Select a clip first."))
        #expect(exposure == .performed)
        #expect(temperature == .performed)
        #expect(reset == .performed)
        #expect(viewModel.timeline.clips[0].colorCorrection == .neutral)
        viewModel.tearDown()
    }

    @Test func realEditorMarksAndClearsRange() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 4, kind: .video))
        viewModel.seek(to: 1)

        let markIn = await viewModel.markIn()
        viewModel.seek(to: 3)
        let markOut = await viewModel.markOut()
        let range = viewModel.exportRange.range
        let clear = await viewModel.clearRange()

        #expect(markIn == .performed)
        #expect(markOut == .performed)
        #expect(range?.start == 1)
        #expect(clear == .performed)
        #expect(viewModel.exportRange.range == nil)
        viewModel.tearDown()
    }

    @Test func realEditorEditsAudioClips() async {
        let harness = TestHarness()
        let music = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [music]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 0)
        _ = await viewModel.addAudio(named: "Music")

        let missing = viewModel.selectAudioClip(track: 9, index: 1)
        let selected = viewModel.selectAudioClip(track: 1, index: 1)
        let moved = await viewModel.moveSelectedAudioClip(seconds: 0.5)
        let trimmed = await viewModel.trimSelectedAudioClip(edge: .trailing, seconds: 1)
        let newTrack = await viewModel.createAudioTrack()
        let deleteBusy = await viewModel.deleteAudioTrack(index: 1)
        let deleteTrack = await viewModel.deleteAudioTrack(index: 2)

        #expect(missing == .skipped("There is no audio clip at track 9, position 1."))
        #expect(selected == .performed)
        #expect(moved == .performed)
        #expect(trimmed == .performed)
        #expect(newTrack == .performed)
        #expect(deleteBusy == .skipped("Delete the clips on this audio track first."))
        #expect(deleteTrack == .performed)
        #expect(viewModel.timeline.audioTracks.count == 1)
        viewModel.tearDown()
    }

    @Test func realEditorDetectsScenes() async {
        let harness = TestHarness()
        harness.sceneDetectionService.cuts = [1]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))

        let unselected = await viewModel.detectScenes()
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)
        let detected = await viewModel.detectScenes()

        #expect(unselected == .skipped("Select a video clip on the timeline first."))
        #expect(detected == .performed)
        #expect(viewModel.timeline.clips.count == 2)
        viewModel.tearDown()
    }

    @Test func realEditorMatchesColorToReferenceClip() async {
        let harness = TestHarness()
        let reference = MediaAsset(name: "Ref", duration: 2, kind: .video)
        let target = MediaAsset(name: "Target", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [reference, target]
        harness.frameColorStatisticsProvider.statisticsByAssetID = [
            reference.id: ColorStatistics(meanRed: 0.9, meanGreen: 0.9, meanBlue: 0.9),
            target.id: ColorStatistics(meanRed: 0.2, meanGreen: 0.2, meanBlue: 0.2)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(target)
        await viewModel.addAssetToTimeline(reference)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        let sameClip = await viewModel.matchColorToClip(index: 1)
        let missing = await viewModel.matchColorToClip(index: 9)
        let matched = await viewModel.matchColorToClip(index: 2)

        #expect(sameClip == .skipped("The reference clip is the selected clip."))
        #expect(missing == .skipped("There is no clip at position 9."))
        #expect(matched == .performed)
        #expect(viewModel.timeline.clips[0].colorCorrection.exposure > 1)
        viewModel.tearDown()
    }

    @Test func realEditorReportsColorMatchFailures() async {
        struct ColorStatisticsTestError: LocalizedError {
            var errorDescription: String? { "Statistics unavailable" }
        }
        let harness = TestHarness()
        harness.mediaLibrary.assets = [
            MediaAsset(name: "Ref", duration: 2, kind: .video),
            MediaAsset(name: "Target", duration: 2, kind: .video)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(harness.mediaLibrary.assets[0])
        await viewModel.addAssetToTimeline(harness.mediaLibrary.assets[1])

        let unselected = await viewModel.matchColorToClip(index: 1)
        viewModel.selectClip(id: viewModel.timeline.clips[1].id)
        harness.frameColorStatisticsProvider.error = ColorStatisticsTestError()
        let failed = await viewModel.matchColorToClip(index: 1)

        #expect(unselected == .skipped("Select the clip to recolor first."))
        #expect(failed == .skipped("Color match failed: Statistics unavailable"))
        viewModel.tearDown()
    }

    @Test func selectedClipCorrectionIsNeutralWithoutSelection() {
        let viewModel = TestHarness().makeViewModel()

        #expect(viewModel.selectedClipCorrection.isNeutral)
        viewModel.tearDown()
    }

    @Test func fillerRemovalTranscribesWhenNeeded() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))]
        )
        harness.transcriptionService.words = [
            TranscriptWord(text: "One", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 1.2, duration: 0.3))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        let outcome = await viewModel.removeFillerWordsFromTranscript()

        #expect(outcome == .performed)
        #expect(viewModel.transcripts[asset.id]?.count == 1)
        #expect(viewModel.timeline.clips[0].duration < 4)
        viewModel.tearDown()
    }

    @Test func realEditorCleansUpSpeechByKind() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 8, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 8))]
        )
        harness.transcriptRepository.transcripts = [
            asset.id: [
                TranscriptWord(text: "One", sourceRange: TimeRange(start: 0, duration: 1)),
                TranscriptWord(text: "um", sourceRange: TimeRange(start: 1.2, duration: 0.3)),
                TranscriptWord(text: "Two", sourceRange: TimeRange(start: 5, duration: 1))
            ]
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.selectAsset(asset)

        let fillers = await viewModel.cleanUpSpeech(kind: .filler, pacing: .natural)
        let retakes = await viewModel.cleanUpSpeech(kind: .retake, pacing: .natural)

        #expect(fillers == .performed)
        #expect(retakes == .skipped("Nothing of that kind to clean."))
        viewModel.tearDown()
    }

    @Test func realEditorDeletesWordByText() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))]
        )
        harness.transcriptRepository.transcripts = [
            asset.id: [
                TranscriptWord(text: "One", sourceRange: TimeRange(start: 0, duration: 1)),
                TranscriptWord(text: "um", sourceRange: TimeRange(start: 1.2, duration: 0.3)),
                TranscriptWord(text: "Two", sourceRange: TimeRange(start: 2, duration: 1))
            ]
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.selectAsset(asset)

        let missing = await viewModel.deleteWordMatching(text: "banana")
        let deleted = await viewModel.deleteWordMatching(text: "UM")

        #expect(missing == .skipped("No \"banana\" in the transcript."))
        #expect(deleted == .performed)
        #expect(viewModel.transcripts[asset.id]?.count == 2)
        #expect(viewModel.timeline.clips[0].duration < 4)
        viewModel.tearDown()
    }

    @Test func realEditorAddsTitleWithText() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let outcome = await viewModel.addTitle(text: "Ramesh gadagoju")
        let empty = await viewModel.addTitle(text: "   ")

        #expect(outcome == .performed)
        #expect(viewModel.timeline.titles.first?.headline == "Ramesh gadagoju")
        #expect(empty == .skipped("The title text is empty."))
        viewModel.tearDown()
    }
}
