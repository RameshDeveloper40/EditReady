import Foundation
import Testing
@testable import EditReady

@Suite("EditorViewModel pending edit preview")
@MainActor
struct EditorViewModelPendingPreviewTests {
    @Test func pendingPlan_sets_preview_clip_ids() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "A", duration: 2, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 2, duration: 3))
            ]
        )

        let viewModel = harness.makeViewModel()
        await viewModel.load()

        // Simulate a pending plan selecting clip 1
        let plan = AgentPlan(
            commands: [.selectClip(index: 1)],
            summary: "Select clip 1"
        )
        // Manually invoke the preview setup — in production this happens in AgentChatViewModel
        viewModel.setPendingEditPreview(plan: plan)

        #expect(viewModel.pendingPreviewClipIDs.count == 1)
        #expect(viewModel.pendingPreviewClipIDs.first == harness.timelineRepository.timeline.clips[0].id)
    }

    @Test func discard_clears_preview() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "A", duration: 2, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 2, duration: 3))
            ]
        )

        let viewModel = harness.makeViewModel()
        await viewModel.load()

        let plan = AgentPlan(commands: [.selectClip(index: 1)], summary: "Select clip 1")
        viewModel.setPendingEditPreview(plan: plan)
        #expect(viewModel.pendingPreviewClipIDs.count == 1)

        // Clear (discard scenario)
        viewModel.setPendingEditPreview(plan: nil)
        #expect(viewModel.pendingPreviewClipIDs.isEmpty)
    }
}
