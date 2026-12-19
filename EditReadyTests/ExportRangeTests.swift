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
        viewModel.markInAtPlayhead()
        viewModel.seek(to: 6)
        viewModel.markOutAtPlayhead()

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

    @Test func effectiveRangeClampsToShorterTimeline() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.exportRange.markIn(at: 4, timelineDuration: 100)
        viewModel.exportRange.markOut(at: 40, timelineDuration: 100)

        #expect(viewModel.effectiveExportRange == TimeRange(start: 4, duration: 6))
        viewModel.tearDown()
    }
}
