import AVFoundation
import CoreImage
import Foundation
import SwiftData
import Testing
@testable import EditReady

@Suite("Color correction values")
struct ColorCorrectionValueTests {
    @Test func neutralIsIdentity() {
        let correction = ColorCorrection()
        #expect(correction.isNeutral)
        #expect(correction.exposure == 0)
        #expect(correction.contrast == 1)
        #expect(correction.saturation == 1)
        #expect(correction.temperature == 0)
    }

    @Test func valuesClampToRanges() {
        let correction = ColorCorrection(exposure: 99, contrast: -5, saturation: 42, temperature: -999)
        #expect(correction.exposure == ColorCorrection.exposureRange.upperBound)
        #expect(correction.contrast == ColorCorrection.contrastRange.lowerBound)
        #expect(correction.saturation == ColorCorrection.saturationRange.upperBound)
        #expect(correction.temperature == ColorCorrection.temperatureRange.lowerBound)
    }

    @Test func positiveTemperatureLowersTargetNeutral() {
        #expect(ColorCorrection(temperature: 100).targetNeutralTemperature < 6500)
        #expect(ColorCorrection(temperature: -100).targetNeutralTemperature > 6500)
    }
}

@Suite("Color correction timeline")
struct ColorCorrectionTimelineTests {
    @Test func setColorCorrectionTargetsOneClip() {
        let first = TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2))
        let second = TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2))
        var timeline = Timeline(clips: [first, second])
        let correction = ColorCorrection(exposure: 1)

        timeline.setColorCorrection(correction, clipID: second.id)

        #expect(timeline.clips[0].colorCorrection == .neutral)
        #expect(timeline.clips[1].colorCorrection == correction)
    }

    @Test func splitPreservesCorrectionOnBothHalves() {
        let correction = ColorCorrection(contrast: 1.4)
        var timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 4), colorCorrection: correction)]
        )

        let didSplit = timeline.split(at: 2)
        #expect(didSplit)
        #expect(timeline.clips.count == 2)
        #expect(timeline.clips.allSatisfy { $0.colorCorrection == correction })
    }

    @Test func cuttingSourceKeepsCorrectionOnRemainingParts() {
        let assetID = UUID()
        let correction = ColorCorrection(saturation: 0.2)
        var timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: assetID,
                    sourceRange: TimeRange(start: 0, duration: 4),
                    colorCorrection: correction
                )
            ]
        )

        timeline.cutSource(assetID: assetID, range: TimeRange(start: 1, duration: 1))

        #expect(timeline.clips.count == 2)
        #expect(timeline.clips.allSatisfy { $0.colorCorrection == correction })
    }

    @Test func entriesMapClipRangesToCorrections() {
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2), colorCorrection: ColorCorrection(exposure: 1)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 3), colorCorrection: ColorCorrection(contrast: 0.5))
            ]
        )
        let entries = ColorCorrectionRenderer.makeEntries(for: timeline)

        #expect(ColorCorrectionRenderer.correction(at: 0.5, in: entries) == ColorCorrection(exposure: 1))
        #expect(ColorCorrectionRenderer.correction(at: 3, in: entries) == ColorCorrection(contrast: 0.5))
        #expect(ColorCorrectionRenderer.correction(at: 50, in: entries) == .neutral)
    }
}

@Suite("Color correction rendering")
struct ColorCorrectionRendererTests {
    private func solidImage(red: CGFloat, green: CGFloat, blue: CGFloat) -> CIImage {
        CIImage(color: CIColor(red: red, green: green, blue: blue))
            .cropped(to: CGRect(x: 0, y: 0, width: 32, height: 32))
    }

    private func averageColor(of image: CIImage) -> (red: Double, green: Double, blue: Double) {
        let context = CIContext(options: nil)
        let average = image.applyingFilter(
            "CIAreaAverage",
            parameters: [kCIInputExtentKey: CIVector(cgRect: image.extent)]
        )
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(
            average,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        return (
            red: Double(bitmap[0]) / 255,
            green: Double(bitmap[1]) / 255,
            blue: Double(bitmap[2]) / 255
        )
    }

    @Test func neutralCorrectionLeavesImageUnchanged() {
        let image = solidImage(red: 0.8, green: 0.2, blue: 0.3)
        let before = averageColor(of: image)
        let after = averageColor(of: ColorCorrectionRenderer.apply(.neutral, to: image))

        #expect(abs(before.red - after.red) < 0.01)
        #expect(abs(before.green - after.green) < 0.01)
        #expect(abs(before.blue - after.blue) < 0.01)
    }

    @Test func desaturationProducesGray() {
        let image = solidImage(red: 0.9, green: 0.1, blue: 0.1)
        let color = averageColor(of: ColorCorrectionRenderer.apply(ColorCorrection(saturation: 0), to: image))

        #expect(abs(color.red - color.green) < 0.03)
        #expect(abs(color.green - color.blue) < 0.03)
    }

    @Test func positiveExposureBrightens() {
        let image = solidImage(red: 0.4, green: 0.4, blue: 0.4)
        let original = averageColor(of: image)
        let brighter = averageColor(of: ColorCorrectionRenderer.apply(ColorCorrection(exposure: 1), to: image))

        #expect(brighter.red > original.red)
    }

    @Test func warmerTemperatureShiftsTowardRed() {
        let image = solidImage(red: 0.5, green: 0.5, blue: 0.5)
        let original = averageColor(of: image)
        let warmed = averageColor(of: ColorCorrectionRenderer.apply(ColorCorrection(temperature: 80), to: image))

        #expect(warmed.red > original.red)
        #expect(warmed.blue < original.blue)
    }
}

@Suite("Color correction persistence")
@MainActor
struct ColorCorrectionPersistenceTests {
    @Test func correctionRoundTripsThroughSwiftData() async throws {
        let container = try ModelContainer(
            for: MediaAssetModel.self,
            TimelineClipModel.self,
            TimelineAudioClipModel.self,
            TimelineAudioTrackModel.self,
            TimelineTitleModel.self,
            TimelineOverlayClipModel.self,
            ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let repository = SwiftDataTimelineRepository(modelContext: container.mainContext)
        let correction = ColorCorrection(exposure: 0.5, contrast: 1.2, saturation: 0.8, temperature: -30)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1), colorCorrection: correction)]
        )

        try await repository.saveTimelines([timeline])
        let loaded = try await repository.loadTimelines().first ?? Timeline()

        #expect(loaded.clips.first?.colorCorrection == correction)
    }
}

@Suite("Color correction editor flow")
@MainActor
struct ColorCorrectionEditorFlowTests {
    @Test func adjustingPreviewPersistsOnCommitAndUndoes() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Clip", duration: 5, kind: .video))
        let clipID = viewModel.timeline.clips[0].id

        viewModel.adjustColorCorrection(ColorCorrection(exposure: 1), forClipID: clipID)
        #expect(viewModel.timeline.clips[0].colorCorrection.exposure == 1)
        #expect(viewModel.timeline.clips[0].colorCorrection.exposure != harness.timelineRepository.timeline.clips.first?.colorCorrection.exposure)

        await viewModel.commitColorCorrection()
        #expect(harness.timelineRepository.timeline.clips.first?.colorCorrection.exposure == 1)

        await viewModel.resetColorCorrection(forClipID: clipID)
        #expect(viewModel.timeline.clips[0].colorCorrection.isNeutral)

        await viewModel.undo()
        #expect(viewModel.timeline.clips[0].colorCorrection.exposure == 1)
        viewModel.tearDown()
    }

    @Test func correctionSurvivesProjectReload() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Clip", duration: 5, kind: .video))
        let clipID = viewModel.timeline.clips[0].id
        viewModel.adjustColorCorrection(ColorCorrection(saturation: 0.5), forClipID: clipID)
        await viewModel.commitColorCorrection()

        let reloaded = harness.makeViewModel()
        await reloaded.load()

        #expect(reloaded.timeline.clips.first?.colorCorrection == ColorCorrection(saturation: 0.5))
        viewModel.tearDown()
        reloaded.tearDown()
    }
}

@Suite("Color correction export")
@MainActor
struct ColorCorrectionExportTests {
    @Test func exportWithCorrectionProducesPlayableMovie() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: UUID(),
                    sourceRange: TimeRange(start: 0, duration: 1),
                    colorCorrection: ColorCorrection(exposure: 0.5, saturation: 0.5)
                )
            ],
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 1)]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        ).export(timeline: timeline, captions: [], captionStyles: CaptionStyleSettings(), range: nil, target: .quality, canvas: .defaultCanvas, to: outputURL)

        let exportedDuration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(exportedDuration.seconds - 1) < 0.3)
    }
}
