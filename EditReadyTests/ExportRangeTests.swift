import Foundation
import Testing
@testable import EditReady

@Suite("Export range state")
struct ExportRangeStateTests {
    @Test func marksClampToTimeline() {
        let state = ExportRangeState()

        state.markIn(at: -3, timelineDuration: 10)
        state.markOut(at: 99, timelineDuration: 10)

        #expect(state.inPoint == 0)
        #expect(state.outPoint == 10)
        #expect(state.range == TimeRange(start: 0, duration: 10))
    }

    @Test func markingInAfterOutClearsOut() {
        let state = ExportRangeState()
        state.markIn(at: 1, timelineDuration: 10)
        state.markOut(at: 4, timelineDuration: 10)

        state.markIn(at: 6, timelineDuration: 10)

        #expect(state.inPoint == 6)
        #expect(state.outPoint == nil)
        #expect(state.range == nil)
    }

    @Test func markingOutBeforeInClearsIn() {
        let state = ExportRangeState()
        state.markIn(at: 5, timelineDuration: 10)

        state.markOut(at: 2, timelineDuration: 10)

        #expect(state.inPoint == nil)
        #expect(state.outPoint == 2)
        #expect(state.range == nil)
    }

    @Test func clearResetsBothPoints() {
        let state = ExportRangeState()
        state.markIn(at: 1, timelineDuration: 10)
        state.markOut(at: 4, timelineDuration: 10)

        state.clear()

        #expect(state.inPoint == nil)
        #expect(state.outPoint == nil)
        #expect(state.range == nil)
    }
}

@Suite("Export range editor flow")
@MainActor
struct ExportRangeEditorFlowTests {
    private struct ExportRangeTestError: LocalizedError {
        var errorDescription: String? { "Export range unavailable" }
    }

    private func makeLoadedViewModel(harness: TestHarness) async -> EditorViewModel {
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 10, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 10)
                )
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func markingUsesPlayheadAndExportHonorsRange() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.seek(to: 2)
        await viewModel.markInAtPlayhead()
        viewModel.seek(to: 6)
        await viewModel.markOutAtPlayhead()

        #expect(viewModel.effectiveExportRange == TimeRange(start: 2, duration: 4))

        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))

        #expect(harness.exportService.exportedRanges.compactMap { $0 } == [TimeRange(start: 2, duration: 4)])
        viewModel.tearDown()
    }

    @Test func exportWithoutRangePassesNil() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)

        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))

        #expect(harness.exportService.exportedRanges.count == 1)
        #expect(harness.exportService.exportedRanges.compactMap { $0 }.isEmpty)
        viewModel.tearDown()
    }

    @Test func rangeIsRestoredAfterRelaunch() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.seek(to: 2)
        await viewModel.markInAtPlayhead()
        viewModel.seek(to: 6)
        await viewModel.markOutAtPlayhead()

        let secondViewModel = harness.makeViewModel()
        await secondViewModel.load()

        #expect(secondViewModel.exportRange.inPoint == 2)
        #expect(secondViewModel.exportRange.outPoint == 6)
        #expect(secondViewModel.effectiveExportRange == TimeRange(start: 2, duration: 4))
        viewModel.tearDown()
        secondViewModel.tearDown()
    }

    @Test func markerFailuresAreReported() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)

        harness.settingsRepository.loadError = ExportRangeTestError()
        await viewModel.loadExportRangeMarkers()
        #expect(viewModel.errorMessage == "Export range unavailable")

        harness.settingsRepository.saveError = ExportRangeTestError()
        viewModel.seek(to: 1)
        await viewModel.markInAtPlayhead()
        #expect(viewModel.errorMessage == "Export range unavailable")
        viewModel.tearDown()
    }

    @Test func captionExportHonorsRange() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 10, kind: .video)]
        harness.transcriptionService.words = [
            TranscriptWord(text: "one", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "two", sourceRange: TimeRange(start: 3, duration: 1)),
            TranscriptWord(text: "three", sourceRange: TimeRange(start: 7, duration: 1))
        ]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 10)
                )
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(harness.mediaLibrary.assets[0])
        viewModel.exportRange.markIn(at: 2, timelineDuration: 10)
        viewModel.exportRange.markOut(at: 6, timelineDuration: 10)

        await viewModel.exportCaptions(to: URL(fileURLWithPath: "/tmp/captions.srt"))

        let srt = harness.documentExportService.writtenTexts.first ?? ""
        #expect(srt.contains("two"))
        #expect(!srt.contains("one"))
        #expect(!srt.contains("three"))
        #expect(srt.contains("00:00:01,000 --> 00:00:02,000"))
        viewModel.tearDown()
    }

    @Test func edlHonorsRange() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 10, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 2, duration: 2))
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.exportRange.markIn(at: 1, timelineDuration: 4)
        viewModel.exportRange.markOut(at: 3, timelineDuration: 4)

        await viewModel.exportEDL(to: URL(fileURLWithPath: "/tmp/edit.edl"))

        let edl = harness.documentExportService.writtenTexts.first ?? ""
        let events = edl.split(separator: "\n").filter { $0.contains("V     C") }
        #expect(events.count == 2)
        #expect(edl.contains("00:00:00:00 00:00:01:00"))
        viewModel.tearDown()
    }

    @Test func fcpxmlHonorsRange() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 10, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 2, duration: 2))
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.exportRange.markIn(at: 1, timelineDuration: 4)
        viewModel.exportRange.markOut(at: 3, timelineDuration: 4)

        await viewModel.exportFCPXML(to: URL(fileURLWithPath: "/tmp/edit.fcpxml"))

        let document = harness.documentExportService.writtenTexts.first ?? ""
        #expect(document.contains("offset=\"0/30000s\""))
        #expect(document.contains("offset=\"30000/30000s\""))
        #expect(document.contains("duration=\"60000/30000s\""))
        viewModel.tearDown()
    }

    @Test func clearRangeResetsHalfSetMarkers() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.exportRange.markIn(at: 3, timelineDuration: 10)

        await viewModel.clearExportRange()

        #expect(viewModel.exportRange.inPoint == nil)
        #expect(viewModel.exportRange.outPoint == nil)
        viewModel.tearDown()
    }

    @Test func effectiveRangeClampsToShorterTimeline() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.exportRange.markIn(at: 4, timelineDuration: 100)
        viewModel.exportRange.markOut(at: 40, timelineDuration: 100)

        #expect(viewModel.effectiveExportRange == TimeRange(start: 4, duration: 6))
        viewModel.tearDown()
    }
}
