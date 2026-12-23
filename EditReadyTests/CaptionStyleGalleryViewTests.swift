import SwiftUI
import Testing
@testable import EditReady

@Suite("Caption style gallery view")
@MainActor
struct CaptionStyleGalleryViewTests {
    private func makePopulatedViewModel() async -> (viewModel: EditorViewModel, asset: MediaAsset) {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Interview", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        viewModel.setTranscriptWords(
            [TranscriptWord(text: "Hello there", sourceRange: TimeRange(start: 0, duration: 1))],
            for: asset.id
        )
        return (viewModel, asset)
    }

    @Test func rendersEmptyGallery() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionSources.isEmpty)
        #expect(viewModel.captionCues.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersPopulatedGallery() async {
        let (viewModel, asset) = await makePopulatedViewModel()

        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionSources == [asset])
        #expect(viewModel.captionCues.first?.text == "Hello there")
        viewModel.tearDown()
    }

    @Test(arguments: CaptionStylePreset.allCases)
    func rendersEachPreset(preset: CaptionStylePreset) async {
        let (viewModel, _) = await makePopulatedViewModel()

        await viewModel.updateCaptionStyle(CaptionStyle(preset: preset), for: nil)
        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionStyle(for: nil).preset == preset)
        viewModel.tearDown()
    }

    @Test(arguments: CaptionPosition.allCases)
    func rendersEachPosition(position: CaptionPosition) async {
        let (viewModel, _) = await makePopulatedViewModel()

        await viewModel.updateCaptionStyle(CaptionStyle(position: position), for: nil)
        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionStyle(for: nil).position == position)
        viewModel.tearDown()
    }

    @Test(arguments: [CaptionStyle.fontScaleRange.lowerBound, CaptionStyle.fontScaleRange.upperBound])
    func rendersFontScaleBounds(scale: Double) async {
        let (viewModel, _) = await makePopulatedViewModel()

        await viewModel.updateCaptionStyle(CaptionStyle(fontScale: scale), for: nil)
        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionStyle(for: nil).normalizedFontScale == scale)
        viewModel.tearDown()
    }

    @Test func rendersSourceSpecificStyle() async {
        let (viewModel, asset) = await makePopulatedViewModel()

        await viewModel.updateCaptionStyle(CaptionStyle(preset: .wordPop, position: .top), for: asset.id)
        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionStyle(for: asset.id).preset == .wordPop)
        #expect(viewModel.captionStyle(for: nil).preset == .classic)
        viewModel.tearDown()
    }

    @Test func rendersMultipleSourcesWithTheirOwnStyles() async {
        let harness = TestHarness()
        let first = MediaAsset(name: "Interview", duration: 10, kind: .video)
        let second = MediaAsset(name: "B-roll", duration: 8, kind: .video)
        harness.mediaLibrary.assets = [first, second]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(first)
        viewModel.setTranscriptWords(
            [TranscriptWord(text: "Hello there", sourceRange: TimeRange(start: 0, duration: 1))],
            for: first.id
        )
        viewModel.setTranscriptWords(
            [TranscriptWord(text: "Second source", sourceRange: TimeRange(start: 0, duration: 1))],
            for: second.id
        )
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .outline, position: .top), for: first.id)
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .wordPop, position: .center), for: second.id)

        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionSources.count == 2)
        #expect(viewModel.captionCues.first?.text == "Hello there")
        #expect(viewModel.captionStyle(for: first.id).preset == .outline)
        #expect(viewModel.captionStyle(for: second.id).preset == .wordPop)
        #expect(viewModel.captionStyle(for: nil).preset == .classic)
        viewModel.tearDown()
    }

    @Test func rendersFallbackPreviewWhenSourceHasNoTimelineClip() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Interview", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.setTranscriptWords(
            [TranscriptWord(text: "Offline words", sourceRange: TimeRange(start: 0, duration: 1))],
            for: asset.id
        )

        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionSources == [asset])
        #expect(viewModel.captionCues.isEmpty)
        viewModel.tearDown()
    }

    private func waitUntil(_ condition: () -> Bool) {
        for _ in 0..<40 {
            if condition() { return }
            ViewHost.drainRunLoop(seconds: 0.05)
        }
    }




    @Test func rendersAnimatedPresetWithoutCaptions() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .wordPop), for: nil)

        ViewHost.render(CaptionStyleGalleryView(viewModel: viewModel))

        #expect(viewModel.captionStyle(for: nil).preset == .wordPop)
        #expect(viewModel.captionCues.isEmpty)
        viewModel.tearDown()
    }
}
