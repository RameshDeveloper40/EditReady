import SwiftUI
import Testing
@testable import EditReady

@Suite("Color inspector view")
@MainActor
struct ColorInspectorViewTests {
    @Test func rendersWithoutSelection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        #expect(viewModel.selectedClipID == nil)
        ViewHost.render(ColorInspectorView(editorViewModel: viewModel))
        viewModel.tearDown()
    }

    @Test func rendersSelectedClipWithNeutralCorrection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Shot", duration: 4, kind: .video))
        viewModel.selectedClipID = viewModel.timeline.clips[0].id

        #expect(viewModel.selectedClipCorrection.isNeutral)
        ViewHost.render(ColorInspectorView(editorViewModel: viewModel))
        viewModel.tearDown()
    }

    @Test func rendersSelectedClipWithAdjustedCorrection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Shot", duration: 4, kind: .video))
        let clipID = viewModel.timeline.clips[0].id
        viewModel.selectedClipID = clipID
        viewModel.adjustColorCorrection(
            ColorCorrection(exposure: 1, contrast: 1.4, saturation: 0.6, temperature: 35),
            forClipID: clipID
        )

        #expect(!viewModel.selectedClipCorrection.isNeutral)
        ViewHost.render(ColorInspectorView(editorViewModel: viewModel))
        viewModel.tearDown()
    }

}
