import AVFoundation
import CoreImage
import Foundation
import SwiftData
import Testing
@testable import EditReady

@Suite("Canvas presets")
struct CanvasPresetTests {
    @Test func presetsExposeExpectedSizes() {
        #expect(CanvasPreset.landscape16x9.canvasSize == CanvasSize(width: 1920, height: 1080))
        #expect(CanvasPreset.portrait9x16.canvasSize == CanvasSize(width: 1080, height: 1920))
        #expect(CanvasPreset.square1x1.canvasSize == CanvasSize(width: 1080, height: 1080))
        #expect(CanvasPreset.classic3x2.canvasSize == CanvasSize(width: 1620, height: 1080))
        #expect(CanvasPreset.cinema239.canvasSize == CanvasSize(width: 1920, height: 804))
    }

    @Test func presetsExposeStableIdentifiersAndTitles() {
        #expect(CanvasPreset.landscape16x9.id == "landscape16x9")
        #expect(CanvasPreset.portrait9x16.id == "portrait9x16")
        #expect(CanvasPreset.square1x1.id == "square1x1")
        #expect(CanvasPreset.classic3x2.id == "classic3x2")
        #expect(CanvasPreset.cinema239.id == "cinema239")
        #expect(CanvasPreset.landscape16x9.title == "16:9 Landscape")
        #expect(CanvasPreset.portrait9x16.title == "9:16 Vertical")
        #expect(CanvasPreset.square1x1.title == "1:1 Square")
        #expect(CanvasPreset.classic3x2.title == "3:2 Classic")
        #expect(CanvasPreset.cinema239.title == "2.39:1 Cinema")
    }

    @Test func aspectRatiosMatchPresetNames() {
        #expect(abs(CanvasPreset.landscape16x9.canvasSize.aspectRatio - 16.0 / 9.0) < 0.01)
        #expect(abs(CanvasPreset.portrait9x16.canvasSize.aspectRatio - 9.0 / 16.0) < 0.01)
        #expect(CanvasPreset.square1x1.canvasSize.aspectRatio == 1)
        #expect(abs(CanvasPreset.classic3x2.canvasSize.aspectRatio - 1.5) < 0.01)
        #expect(abs(CanvasPreset.cinema239.canvasSize.aspectRatio - 2.39) < 0.01)
    }

    @Test func matchingFindsPresetByStoredDimensions() {
        for preset in CanvasPreset.allCases {
            #expect(CanvasPreset.matching(preset.canvasSize) == preset)
        }
    }

    @Test func matchingReturnsNilForCustomSize() {
        #expect(CanvasPreset.matching(CanvasSize(width: 1000, height: 1000)) == nil)
    }

    @Test func sizesClampToUsableDimensions() {
        let clamped = CanvasSize(width: 0, height: -10)
        #expect(clamped.width == 2)
        #expect(clamped.height == 2)
    }

    @Test func defaultCanvasIsLandscape() {
        #expect(CanvasSize.defaultCanvas == CanvasPreset.landscape16x9.canvasSize)
    }
}

@Suite("Canvas framing")
struct CanvasFramingTests {
    private let canvasSize = CGSize(width: 1080, height: 1920)

    private func solidImage(origin: CGPoint, size: CGSize) -> CIImage {
        CIImage(color: .white).cropped(
            to: CGRect(origin: origin, size: size)
        )
    }

    private func color(at point: CGPoint, of image: CIImage) -> (red: Double, green: Double, blue: Double) {
        let context = CIContext(options: nil)
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(
            image.cropped(to: CGRect(x: point.x, y: point.y, width: 1, height: 1)),
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: point.x, y: point.y, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        return (
            red: Double(bitmap[0]) / 255,
            green: Double(bitmap[1]) / 255,
            blue: Double(bitmap[2]) / 255
        )
    }

    private func isWhite(_ color: (red: Double, green: Double, blue: Double)) -> Bool {
        color.red > 0.9 && color.green > 0.9 && color.blue > 0.9
    }

    private func isBlack(_ color: (red: Double, green: Double, blue: Double)) -> Bool {
        color.red < 0.1 && color.green < 0.1 && color.blue < 0.1
    }

    @Test func fittedImageFillsCanvasExtent() {
        let fitted = ColorVideoComposition.aspectFit(
            solidImage(origin: .zero, size: CGSize(width: 320, height: 240)),
            in: canvasSize
        )
        #expect(fitted.extent == CGRect(origin: .zero, size: canvasSize))
    }

    @Test func wideImageIsCenteredWithLetterbox() {
        let fitted = ColorVideoComposition.aspectFit(
            solidImage(origin: .zero, size: CGSize(width: 320, height: 240)),
            in: canvasSize
        )
        #expect(isWhite(color(at: CGPoint(x: 540, y: 960), of: fitted)))
        #expect(isBlack(color(at: CGPoint(x: 540, y: 100), of: fitted)))
        #expect(isBlack(color(at: CGPoint(x: 540, y: 1800), of: fitted)))
    }

    @Test func sourceOriginOffsetDoesNotShiftFit() {
        let fitted = ColorVideoComposition.aspectFit(
            solidImage(origin: CGPoint(x: 40, y: 30), size: CGSize(width: 320, height: 240)),
            in: canvasSize
        )
        #expect(isWhite(color(at: CGPoint(x: 5, y: 960), of: fitted)))
        #expect(isWhite(color(at: CGPoint(x: 540, y: 580), of: fitted)))
    }

    @Test func tallImageIsCenteredWithPillarbox() {
        let fitted = ColorVideoComposition.aspectFit(
            solidImage(origin: .zero, size: CGSize(width: 160, height: 320)),
            in: canvasSize
        )
        #expect(isWhite(color(at: CGPoint(x: 540, y: 960), of: fitted)))
        #expect(isBlack(color(at: CGPoint(x: 20, y: 960), of: fitted)))
        #expect(isBlack(color(at: CGPoint(x: 1060, y: 960), of: fitted)))
    }

    @Test func emptyImageFillsWithBlackCanvas() {
        let fitted = ColorVideoComposition.aspectFit(
            CIImage.empty(),
            in: canvasSize
        )
        #expect(fitted.extent == CGRect(origin: .zero, size: canvasSize))
    }
}

@Suite("Canvas use cases")
@MainActor
struct CanvasUseCaseTests {
    @Test func saveCanvasPersistsThroughRepository() async throws {
        let settings = StubProjectSettingsRepository()
        let saved = try await SaveCanvasUseCase(settingsRepository: settings)
            .execute(CanvasPreset.cinema239.canvasSize)
        #expect(saved == CanvasPreset.cinema239.canvasSize)
        #expect(settings.canvasSize == CanvasPreset.cinema239.canvasSize)
    }

    @Test func loadProjectReturnsSavedCanvas() async throws {
        let settings = StubProjectSettingsRepository()
        settings.canvasSize = CanvasPreset.square1x1.canvasSize
        let project = try await LoadProjectUseCase(
            mediaLibrary: StubMediaLibrary(),
            timelineRepository: StubTimelineRepository(),
            settingsRepository: settings
        ).execute()
        #expect(project.canvas == CanvasPreset.square1x1.canvasSize)
    }

    @Test func loadProjectFallsBackToDefaultCanvas() async throws {
        let project = try await LoadProjectUseCase(
            mediaLibrary: StubMediaLibrary(),
            timelineRepository: StubTimelineRepository(),
            settingsRepository: StubProjectSettingsRepository()
        ).execute()
        #expect(project.canvas == .defaultCanvas)
    }

    @Test func settingsRepositoryRoundTripsCanvas() async throws {
        let container = try ModelContainer(
            for: ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataProjectSettingsRepository(modelContext: container.mainContext)
        #expect(try await repository.loadCanvasSize() == nil)

        try await repository.saveCanvasSize(CanvasPreset.portrait9x16.canvasSize)
        #expect(try await repository.loadCanvasSize() == CanvasPreset.portrait9x16.canvasSize)

        try await repository.saveProjectName("My Film")
        try await repository.saveCanvasSize(CanvasPreset.cinema239.canvasSize)
        #expect(try await repository.loadCanvasSize() == CanvasPreset.cinema239.canvasSize)
        #expect(try await repository.loadProjectName() == "My Film")
    }
}

private struct CanvasTestError: LocalizedError {
    var errorDescription: String? { "Canvas save failed" }
}

@Suite("Canvas editor flow")
@MainActor
struct CanvasEditorFlowTests {
    @Test func setCanvasPersistsAndRefreshesPreview() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.canvas == .defaultCanvas)

        await viewModel.setCanvas(.portrait9x16)

        #expect(viewModel.canvas == CanvasPreset.portrait9x16.canvasSize)
        #expect(harness.settingsRepository.canvasSize == CanvasPreset.portrait9x16.canvasSize)
        #expect(harness.playbackService.requestedCanvases.last == CanvasPreset.portrait9x16.canvasSize)
        viewModel.tearDown()
    }

    @Test func setCanvasFailureKeepsCanvasAndShowsError() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        harness.settingsRepository.saveError = CanvasTestError()

        await viewModel.setCanvas(.square1x1)

        #expect(viewModel.canvas == .defaultCanvas)
        #expect(viewModel.errorMessage == "Canvas save failed")
        viewModel.tearDown()
    }

    @Test func exportForwardsCurrentCanvas() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        await viewModel.setCanvas(.square1x1)

        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))

        #expect(harness.exportService.exportedCanvases == [CanvasPreset.square1x1.canvasSize])
        viewModel.tearDown()
    }
}

@Suite("Canvas media pipeline")
@MainActor
struct CanvasMediaPipelineTests {
    @Test func portraitExportProducesPortraitVideoTrack() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let mediaLibrary = PipelineMediaLibrary(mediaURL: sourceURL)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(mediaLibrary: mediaLibrary)
            .export(
                timeline: timeline,
                captions: [],
                captionStyles: CaptionStyleSettings(),
                range: nil,
                target: .quality,
                canvas: CanvasPreset.portrait9x16.canvasSize,
                to: outputURL
            )

        let asset = AVURLAsset(url: writtenURL)
        let videoTrack = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let naturalSize = try await videoTrack.load(.naturalSize)
        #expect(naturalSize == CGSize(width: 1080, height: 1920))
    }

    @Test func playbackWithCanvasUsesCanvasRenderSize() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let mediaLibrary = PipelineMediaLibrary(mediaURL: sourceURL)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let canvas = CanvasPreset.portrait9x16.canvasSize

        let playerItem = try await AVTimelinePlaybackService(mediaLibrary: mediaLibrary)
            .makePlayerItem(for: timeline, canvas: canvas)

        #expect(
            playerItem.videoComposition?.renderSize
                == CGSize(width: canvas.width, height: canvas.height)
        )
    }
}
