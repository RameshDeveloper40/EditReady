import Foundation
import Testing
@testable import EditReady

@MainActor
@Suite("EditorViewModel overlays")
struct EditorViewModelOverlayTests {
    func makeViewModel() -> (EditorViewModel, TestHarness) {
        let harness = TestHarness()
        return (harness.makeViewModel(), harness)
    }

    @Test func addOverlayClipAppearsInTimeline() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(
            at: 2,
            assetID: asset.id,
            sourceRange: TimeRange(start: 0, duration: 3)
        )
        #expect(viewModel.overlayClips.count == 1)
        #expect(viewModel.overlayClips[0].timelineStart == 2)
        #expect(viewModel.overlayClips[0].duration == 3)
    }

    @Test func addOverlayClipRejectsOverlapAndPresentsError() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        await viewModel.addOverlayClip(at: 2, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        #expect(viewModel.overlayClips.count == 1)
        #expect(viewModel.errorMessage != nil)
    }

    @Test func deleteOverlayClipRemovesAndClearsSelection() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 3))
        let id = viewModel.overlayClips[0].id
        viewModel.selectOverlayClip(id: id)
        await viewModel.deleteOverlayClip(id: id)
        #expect(viewModel.overlayClips.isEmpty)
        #expect(viewModel.selectedOverlayClipID == nil)
    }

    @Test func moveOverlayClipUpdatesPosition() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
        await viewModel.addOverlayClip(at: 5, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
        let firstID = viewModel.overlayClips[0].id
        await viewModel.moveOverlayClip(id: firstID, toTimelineStart: 7)
        #expect(viewModel.overlayClips.map(\.timelineStart) == [5, 7])
    }

    @Test func moveOverlayClipRejectsOverlap() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        await viewModel.addOverlayClip(at: 5, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
        let secondID = viewModel.overlayClips[1].id
        await viewModel.moveOverlayClip(id: secondID, toTimelineStart: 1)
        #expect(viewModel.overlayClips.map(\.timelineStart) == [0, 5])
        #expect(viewModel.errorMessage != nil)
    }

    @Test func trimOverlayClipLeadingShiftsStart() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 2, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        let id = viewModel.overlayClips[0].id
        viewModel.trimOverlayClip(id: id, edge: .leading, by: 1)
        #expect(viewModel.overlayClips[0].sourceRange == TimeRange(start: 1, duration: 3))
        #expect(viewModel.overlayClips[0].timelineStart == 3)
    }

    @Test func splitOverlayAtPlayheadProducesTwoClips() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        let id = viewModel.overlayClips[0].id
        viewModel.playheadSeconds = 2
        viewModel.selectOverlayClip(id: id)
        let outcome = await viewModel.splitOverlayAtPlayhead()
        #expect(outcome == .performed)
        #expect(viewModel.overlayClips.count == 2)
        #expect(viewModel.overlayClips[0].sourceRange == TimeRange(start: 0, duration: 2))
        #expect(viewModel.overlayClips[1].sourceRange == TimeRange(start: 2, duration: 2))
        #expect(viewModel.overlayClips[1].timelineStart == 2)
    }

    @Test func canSplitOverlayAtPlayheadMirrorsGuards() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 4))
        let id = viewModel.overlayClips[0].id
        viewModel.playheadSeconds = 2
        viewModel.selectOverlayClip(id: id)
        #expect(viewModel.canSplitOverlayAtPlayhead())
        viewModel.playheadSeconds = 0.01
        #expect(!viewModel.canSplitOverlayAtPlayhead())
    }

    @Test func toggleOverlayClipSelectionTracksMultiple() async {
        let (viewModel, _) = makeViewModel()
        let asset = MediaAsset(name: "b-roll", duration: 10, kind: .video)
        viewModel.assets = [asset]
        await viewModel.addOverlayClip(at: 0, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
        await viewModel.addOverlayClip(at: 3, assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
        let first = viewModel.overlayClips[0].id
        let second = viewModel.overlayClips[1].id
        viewModel.selectOverlayClip(id: first)
        viewModel.toggleOverlayClipSelection(id: second, extending: true)
        #expect(viewModel.selectedOverlayClipIDs == [first, second])
        viewModel.toggleOverlayClipSelection(id: first, extending: true)
        #expect(viewModel.selectedOverlayClipIDs == [second])
    }
}
