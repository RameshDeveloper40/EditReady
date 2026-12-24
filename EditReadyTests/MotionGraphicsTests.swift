import AVFoundation
import AppKit
import Foundation
import SwiftData
import Testing
@testable import EditReady

@Suite("Motion graphics timeline")
struct MotionGraphicsTimelineTests {
    @Test func appendTitleKeepsTitlesSortedByStart() {
        var timeline = Timeline()
        let later = MotionGraphicsTemplate(style: .title, timelineStart: 5)
        let earlier = MotionGraphicsTemplate(style: .lowerThird, timelineStart: 1)

        timeline.appendTitle(later)
        timeline.appendTitle(earlier)

        #expect(timeline.titles.map(\.id) == [earlier.id, later.id])
    }

    @Test func updateTitleReplacesFieldsAndResorts() {
        var timeline = Timeline()
        var title = MotionGraphicsTemplate(style: .title, timelineStart: 2)
        timeline.appendTitle(title)

        title.headline = "Renamed"
        title.timelineStart = 0
        timeline.updateTitle(title)

        #expect(timeline.titles.first?.headline == "Renamed")
        #expect(timeline.titles.first?.timelineStart == 0)
    }

    @Test func deleteTitleRemovesIt() {
        var timeline = Timeline()
        let title = MotionGraphicsTemplate(style: .dataCard, timelineStart: 0)
        timeline.appendTitle(title)

        timeline.deleteTitle(id: title.id)

        #expect(timeline.titles.isEmpty)
        #expect(timeline.title(id: title.id) == nil)
    }

    @Test func activeTitleFindsTemplateUnderPlayhead() {
        let timeline = Timeline(
            titles: [
                MotionGraphicsTemplate(style: .lowerThird, timelineStart: 0, duration: 2),
                MotionGraphicsTemplate(style: .title, timelineStart: 4, duration: 2)
            ]
        )

        #expect(timeline.activeTitle(at: 1)?.style == .lowerThird)
        #expect(timeline.activeTitle(at: 4.5)?.style == .title)
        #expect(timeline.activeTitle(at: 3) == nil)
    }

    @Test func durationIncludesTitles() {
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))],
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 5, duration: 2)]
        )

        #expect(timeline.duration == 7)
    }

    @Test func titleTimeRangeClampsNegativeStart() {
        let title = MotionGraphicsTemplate(style: .title, timelineStart: -3, duration: 0.01)

        #expect(title.timelineStart == 0)
        #expect(title.duration == 0.1)
    }
}

@Suite("Motion graphics layout")
struct MotionGraphicsLayoutTests {
    private let size = CGSize(width: 1920, height: 1080)

    @Test func layoutIsDeterministic() {
        for style in MotionGraphicsStyle.allCases {
            let first = MotionGraphicsLayout.frames(for: style, in: size)
            let second = MotionGraphicsLayout.frames(for: style, in: size)
            #expect(first == second)
        }
    }

    @Test func framesStayInsideRenderBounds() {
        for style in MotionGraphicsStyle.allCases {
            let frames = MotionGraphicsLayout.frames(for: style, in: size)
            let all = [frames.accentBar, frames.headline, frames.subheadline]
            for rect in all {
                #expect(rect.minX >= 0)
                #expect(rect.minY >= 0)
                #expect(rect.maxX <= size.width)
                #expect(rect.maxY <= size.height)
                #expect(rect.width > 0)
                #expect(rect.height > 0)
            }
        }
    }

    @Test func stylesPlaceContentDifferently() {
        let lowerThird = MotionGraphicsLayout.frames(for: .lowerThird, in: size)
        let title = MotionGraphicsLayout.frames(for: .title, in: size)
        let dataCard = MotionGraphicsLayout.frames(for: .dataCard, in: size)

        #expect(lowerThird.headline != title.headline)
        #expect(title.headline != dataCard.headline)
        #expect(dataCard.headline.minX > size.width / 2)
    }
}

@Suite("Motion graphics persistence")
@MainActor
struct MotionGraphicsPersistenceTests {
    @Test func titleRoundTripsThroughSwiftData() async throws {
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
        let title = MotionGraphicsTemplate(
            style: .dataCard,
            headline: "98%",
            subheadline: "Coverage",
            accentColor: RGBAColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.5),
            textColor: RGBAColor(red: 0.9, green: 0.8, blue: 0.7),
            timelineStart: 2.5,
            duration: 4
        )
        let timeline = Timeline(titles: [title])

        try await repository.saveTimelines([timeline])
        let loaded = try await repository.loadTimelines().first ?? Timeline()

        #expect(loaded.titles == [title])
        #expect(loaded == timeline)
    }
}

@Suite("Motion graphics export")
@MainActor
struct MotionGraphicsExportTests {
    private final class ExportMediaLibrary: MediaLibraryRepository {
        let mediaURL: URL

        init(mediaURL: URL) {
            self.mediaURL = mediaURL
        }

        func importMedia(from url: URL) async throws -> MediaAsset {
            MediaAsset(name: "Test", duration: 1, kind: .video)
        }

        func loadMedia() async throws -> [MediaAsset] { [] }

        func url(for assetID: UUID) async throws -> URL { mediaURL }

        func delete(assetID: UUID) async throws {}
    }

    @Test func exportBakesTitleIntoFrames() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))],
            titles: [
                MotionGraphicsTemplate(
                    style: .lowerThird,
                    headline: "Baked",
                    subheadline: "Title",
                    accentColor: RGBAColor(red: 1, green: 0, blue: 0),
                    textColor: .white,
                    timelineStart: 0,
                    duration: 1
                )
            ]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: ExportMediaLibrary(mediaURL: sourceURL)
        ).export(timeline: timeline, captions: [], captionStyles: CaptionStyleSettings(), range: nil, target: .quality, canvas: .defaultCanvas, to: outputURL)
        #expect(FileManager.default.fileExists(atPath: writtenURL.path))

        let asset = AVURLAsset(url: writtenURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(at: CMTime(seconds: 0.3, preferredTimescale: 600))
        let redRow = try #require(redPixelAverageRow(image))
        #expect(redRow > 0.5)
    }

    private func redPixelAverageRow(_ image: CGImage) -> Double? {
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var rows: [Int] = []
        for index in stride(from: 0, to: pixels.count, by: 4) {
            if pixels[index] > 150, pixels[index + 1] < 100, pixels[index + 2] < 100 {
                rows.append((index / 4) / width)
            }
        }
        guard !rows.isEmpty else { return nil }
        return Double(rows.reduce(0, +)) / Double(rows.count) / Double(height)
    }
}

@Suite("Motion graphics geometry")
struct MotionGraphicsGeometryTests {
    private let size = CGSize(width: 1920, height: 1080)

    @Test func previewFramesMirrorExportFrames() {
        for style in MotionGraphicsStyle.allCases {
            let export = MotionGraphicsLayout.frames(for: style, in: size)
            let preview = MotionGraphicsLayout.displayFrames(for: style, in: size)
            #expect(preview.accentBar == mirrored(export.accentBar))
            #expect(preview.headline == mirrored(export.headline))
            #expect(preview.subheadline == mirrored(export.subheadline))
        }
    }

    @Test func centeredTitleKeepsHeadlineAboveSubheadline() {
        let export = MotionGraphicsLayout.frames(for: .title, in: size)
        let preview = MotionGraphicsLayout.displayFrames(for: .title, in: size)

        #expect(export.headline.minY > export.subheadline.minY)
        #expect(preview.headline.minY < preview.subheadline.minY)
    }

    private func mirrored(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height)
    }
}

@Suite("Title editing flow")
@MainActor
struct TitleEditingFlowTests {
    @Test func addTitleSelectsItAndPersists() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()

        await viewModel.addTitle(style: .lowerThird)

        #expect(viewModel.timeline.titles.count == 1)
        #expect(viewModel.selectedTitleID == viewModel.timeline.titles.first?.id)
        #expect(viewModel.selectedTitle?.style == .lowerThird)
        #expect(harness.timelineRepository.timeline.titles.count == 1)
        viewModel.tearDown()
    }

    @Test func applyingEditsUpdatesTimeline() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .title)
        var edited = try #require(viewModel.selectedTitle)
        edited.headline = "New headline"
        edited.accentColor = RGBAColor(red: 1, green: 0, blue: 0)

        await viewModel.applyTitleEdits(edited)

        #expect(viewModel.timeline.titles.first?.headline == "New headline")
        #expect(viewModel.timeline.titles.first?.accentColor.red == 1)
        viewModel.tearDown()
    }

    @Test func deleteSelectedTitleAndUndoRestoresIt() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .dataCard)

        await viewModel.deleteSelectedClip()
        #expect(viewModel.timeline.titles.isEmpty)
        #expect(viewModel.selectedTitleID == nil)

        await viewModel.undo()
        #expect(viewModel.timeline.titles.count == 1)
        viewModel.tearDown()
    }

    @Test func activeTitleFollowsPlayhead() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .title)

        #expect(viewModel.activeTitle?.style == .title)
        viewModel.seek(to: 10)
        #expect(viewModel.activeTitle == nil)
        viewModel.tearDown()
    }
}
