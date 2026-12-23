import CoreGraphics
import AppKit
import Foundation
import QuartzCore
import SwiftData
import Testing
@testable import EditReady

@Suite("Caption styles")
struct CaptionStyleTests {
    @Test func presetsAreDistinctAndOnlyWordPopIsAnimated() {
        let titles = CaptionStylePreset.allCases.map(\.title)
        #expect(Set(titles).count == titles.count)
        #expect(CaptionStylePreset.wordPop.isAnimated)
        #expect(!CaptionStylePreset.classic.isAnimated)
        #expect(CaptionStylePreset.classic.usesBackground)
        #expect(!CaptionStylePreset.outline.usesBackground)
    }

    @Test func fontScaleClampsToRange() {
        #expect(CaptionStyle(fontScale: 5).normalizedFontScale == CaptionStyle.fontScaleRange.upperBound)
        #expect(CaptionStyle(fontScale: -1).normalizedFontScale == CaptionStyle.fontScaleRange.lowerBound)
        #expect(CaptionStyle(fontScale: 1.2).normalizedFontScale == 1.2)
    }

    @Test func effectiveScaleAppliesPresetMultiplier() {
        let style = CaptionStyle(preset: .wordPop, fontScale: 1.5)
        #expect(abs(style.effectiveFontScale - 1.5 * CaptionStylePreset.wordPop.fontScaleMultiplier) < 0.001)
    }

    @Test func sourceOverrideFallsBackToDefault() {
        let sourceID = UUID()
        var settings = CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .classic))
        settings.setStyle(CaptionStyle(preset: .bold), for: sourceID)

        #expect(settings.style(for: sourceID).preset == .bold)
        #expect(settings.style(for: UUID()).preset == .classic)
        #expect(settings.style(for: nil).preset == .classic)
    }

    @Test func resetRemovesOverrideAndRestoresDefault() {
        let sourceID = UUID()
        var settings = CaptionStyleSettings()
        settings.setStyle(CaptionStyle(preset: .boxed), for: sourceID)
        settings.resetStyle(for: sourceID)
        #expect(settings.style(for: sourceID) == settings.defaultStyle)
    }

    @Test func settingsRoundTripThroughJSON() throws {
        var settings = CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .outline, position: .top, fontScale: 1.4))
        settings.setStyle(CaptionStyle(preset: .wordPop, position: .center), for: UUID())
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(CaptionStyleSettings.self, from: data)
        #expect(decoded == settings)
    }

    @Test func generatedCuesCarryTheirSourceAsset() {
        let assetID = UUID()
        let timeline = Timeline(
            clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 5))]
        )
        let words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 0.5)),
            TranscriptWord(text: "world", sourceRange: TimeRange(start: 0.6, duration: 0.5))
        ]

        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: [assetID: words])

        #expect(cues.count == 1)
        #expect(cues.first?.sourceAssetID == assetID)
    }
}

@Suite("Caption style persistence")
@MainActor
struct CaptionStylePersistenceTests {
    @Test func stylesRoundTripThroughSwiftData() async throws {
        let container = try ModelContainer(
            for: ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataProjectSettingsRepository(modelContext: container.mainContext)
        #expect(try await repository.loadCaptionStyles() == nil)
        try await repository.saveProjectName("My Film")

        var settings = CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .bold))
        settings.setStyle(CaptionStyle(preset: .wordPop, position: .top), for: UUID())
        try await repository.saveCaptionStyles(settings)

        #expect(try await repository.loadCaptionStyles() == settings)
        #expect(try await repository.loadProjectName() == "My Film")
    }

    @Test func corruptStylesThrowDescriptiveError() async throws {
        let container = try ModelContainer(
            for: ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(
            ProjectSettingsModel(
                identifier: "project-settings",
                projectName: "Test",
                captionStylesData: Data("not json".utf8)
            )
        )
        try context.save()
        let repository = SwiftDataProjectSettingsRepository(modelContext: context)

        await #expect(throws: CaptionStyleError.self) {
            try await repository.loadCaptionStyles()
        }
    }
}

@Suite("Caption style errors")
struct CaptionStyleErrorTests {
    @Test func unreadableErrorIncludesTheReason() {
        #expect(
            CaptionStyleError.unreadable(reason: "bad JSON").errorDescription
                == "Saved caption styles could not be read: bad JSON"
        )
    }
}

@Suite("Caption style editor flow")
@MainActor
struct CaptionStyleEditorFlowTests {
    @Test func loadAppliesSavedStyles() async {
        let harness = TestHarness()
        harness.settingsRepository.captionStyles = CaptionStyleSettings(
            defaultStyle: CaptionStyle(preset: .bold, position: .top)
        )
        let viewModel = harness.makeViewModel()

        await viewModel.load()

        #expect(viewModel.captionStyle(for: nil).preset == .bold)
        #expect(viewModel.captionStyle(for: nil).position == .top)
        viewModel.tearDown()
    }

    @Test func updatePersistsAndUpdatesState() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.updateCaptionStyle(CaptionStyle(preset: .boxed, fontScale: 1.3), for: nil)

        #expect(viewModel.captionStyle(for: nil).preset == .boxed)
        #expect(harness.settingsRepository.captionStyles?.defaultStyle.preset == .boxed)
        viewModel.tearDown()
    }

    @Test func resetRestoresTheDefaultStyleAndPersists() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .boxed), for: nil)

        await viewModel.resetCaptionStyle(for: nil)

        #expect(viewModel.captionStyle(for: nil).preset == .classic)
        #expect(harness.settingsRepository.captionStyles?.defaultStyle.preset == .classic)
        viewModel.tearDown()
    }

    @Test func saveFailureKeepsPreviousStyleAndShowsError() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        harness.settingsRepository.saveError = MediaTestFailure()

        await viewModel.updateCaptionStyle(CaptionStyle(preset: .boxed), for: nil)

        #expect(viewModel.captionStyle(for: nil).preset == .classic)
        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func currentCaptionUsesItsSourceStyle() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .wordPop), for: asset.id)
        viewModel.toggleCaptions()
        viewModel.seek(to: 1.5)

        #expect(viewModel.currentCaptionCue?.sourceAssetID == asset.id)
        #expect(viewModel.captionStyle(for: viewModel.currentCaptionCue?.sourceAssetID).preset == .wordPop)
        viewModel.tearDown()
    }

    @Test func exportForwardsCaptionStyles() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        await viewModel.updateCaptionStyle(CaptionStyle(preset: .outline), for: nil)

        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))

        #expect(harness.exportService.exportedCaptionStyles.last?.defaultStyle.preset == .outline)
        viewModel.tearDown()
    }
}

@Suite("Caption layer rendering")
@MainActor
struct CaptionLayerTests {
    @Test func layersRespectPerSourcePositionAndPreset() {
        let bottomSource = UUID()
        let topSource = UUID()
        var styles = CaptionStyleSettings()
        styles.setStyle(CaptionStyle(preset: .classic, position: .bottom), for: bottomSource)
        styles.setStyle(CaptionStyle(preset: .wordPop, position: .top), for: topSource)
        let captions = [
            CaptionCue(
                text: "bottom",
                range: TimeRange(start: 0, duration: 1),
                sourceAssetID: bottomSource
            ),
            CaptionCue(
                text: "top",
                range: TimeRange(start: 1, duration: 1),
                sourceAssetID: topSource
            )
        ]

        let layers = CaptionAnimation.makeCaptionLayers(
            captions: captions,
            styles: styles,
            renderSize: CGSize(width: 1920, height: 1080),
            totalDuration: 5
        )

        #expect(layers.count == 2)
        let bottomLayer = layers.first
        let topLayer = layers.last
        #expect((bottomLayer?.frame.minY ?? 0) < (topLayer?.frame.minY ?? 0))
        #expect(layers.last?.sublayers?.contains { $0.animationKeys()?.contains("wordPop") == true } == true)
        #expect(layers.first?.sublayers?.contains { $0.animationKeys()?.contains("wordPop") == true } != true)
    }

    private func cue(_ text: String, preset: CaptionStylePreset) -> CALayer? {
        CaptionAnimation.makeCaptionLayers(
            captions: [CaptionCue(text: text, range: TimeRange(start: 0, duration: 2))],
            styles: CaptionStyleSettings(defaultStyle: CaptionStyle(preset: preset)),
            renderSize: CGSize(width: 1920, height: 1080),
            totalDuration: 5
        ).first
    }

    @Test func outlinePresetStrokesText() {
        let layer = cue("Outlined", preset: .outline) as? CATextLayer
        let attributed = layer?.string as? NSAttributedString

        let strokeWidth = attributed?.attribute(.strokeWidth, at: 0, effectiveRange: nil) as? Double
        #expect((strokeWidth ?? 0) < 0)
        #expect(layer?.backgroundColor == nil)
    }

    @Test func wordPopAnimatesEachWordSeparately() {
        let container = cue("one two three", preset: .wordPop)
        let wordLayers = container?.sublayers ?? []

        #expect(wordLayers.count == 3)
        let beginTimes = wordLayers.compactMap {
            ($0.animation(forKey: "wordPop") as? CAKeyframeAnimation)?.beginTime
        }
        #expect(Set(beginTimes).count == 3)
    }

    @Test func backgroundPresetsKeepTheirBox() {
        for preset in [CaptionStylePreset.classic, .bold, .boxed] {
            let layer = cue("Boxed", preset: preset) as? CATextLayer
            #expect(layer?.backgroundColor != nil)
        }
    }

    @Test func cuesOutsideTheTimelineAreDropped() {
        let layers = CaptionAnimation.makeCaptionLayers(
            captions: [
                CaptionCue(text: "past", range: TimeRange(start: 10, duration: 1)),
                CaptionCue(text: "inside", range: TimeRange(start: 1, duration: 1))
            ],
            styles: CaptionStyleSettings(),
            renderSize: CGSize(width: 1920, height: 1080),
            totalDuration: 5
        )
        #expect(layers.count == 1)
    }
}

private struct MediaTestFailure: LocalizedError {
    var errorDescription: String? { "Media test failure" }
}
