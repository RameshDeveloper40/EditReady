import Foundation
import Testing
@testable import EditReady

@Suite("EditorViewModel clip speed")
@MainActor
struct EditorViewModelSpeedTests {
    @Test func selectedClipIsNilWhenNothingSelected() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.selectedClip == nil)
        viewModel.tearDown()
    }

    @Test func setClipSpeedChangesClipAndTimelineDuration() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        let before = viewModel.timeline.duration
        viewModel.setClipSpeed(2)
        await viewModel.commitClipSpeed()

        #expect(viewModel.selectedClip?.speed == 2)
        #expect(abs(viewModel.selectedClip!.duration - 5) < 0.001)
        #expect(abs(viewModel.timeline.duration - before / 2) < 0.001)
        viewModel.tearDown()
    }

    @Test func setClipFreezeFrameHoldsOneFrame() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        viewModel.setClipFreezeFrame(2)

        #expect(viewModel.selectedClip?.freezeFrameTime == 2)
        #expect(abs(viewModel.selectedClip!.duration - 4) < 0.001)

        viewModel.setClipFreezeFrame(nil)
        #expect(viewModel.selectedClip?.freezeFrameTime == nil)
        viewModel.tearDown()
    }

    @Test func resetClipSpeedReturnsToNormal() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        viewModel.setClipSpeed(0.5)
        viewModel.setClipFreezeFrame(1)
        await viewModel.resetClipSpeed()

        #expect(viewModel.selectedClip?.speed == 1)
        #expect(viewModel.selectedClip?.freezeFrameTime == nil)
        viewModel.tearDown()
    }

    @Test func setClipSpeedWithNoSelectionIsIgnored() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.setClipSpeed(2)
        #expect(viewModel.timeline.clips.isEmpty)
        viewModel.tearDown()
    }
}
