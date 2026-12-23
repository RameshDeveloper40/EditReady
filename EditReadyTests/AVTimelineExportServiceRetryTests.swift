import AVFoundation
import Foundation
import Testing
@testable import EditReady

@MainActor
private final class ExportProgressRecorder {
    var values: [Double] = []
}

@Suite("Timeline export size limit")
@MainActor
struct AVTimelineExportServiceRetryTests {
    @Test func exportRetriesWithoutLimitWhenTheLimitIsTooSmall() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        ).export(
            timeline: timeline,
            captions: [],
            captionStyles: CaptionStyleSettings(),
            range: nil,
            target: ExportTarget(megabytes: 0.001),
            canvas: .defaultCanvas,
            to: outputURL
        )

        let size = try FileManager.default.attributesOfItem(atPath: writtenURL.path)[.size] as? Int64 ?? 0
        #expect(size > 0)
        let duration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(duration.seconds - 1) < 0.3)
    }

    @Test func fileLengthLimitFailureMatchesDirectAndNestedErrors() {
        let direct = NSError(
            domain: AVFoundationErrorDomain,
            code: AVError.maximumFileSizeReached.rawValue
        )
        let nested = NSError(
            domain: "com.example.export",
            code: 1,
            userInfo: [NSUnderlyingErrorKey: direct]
        )
        let unrelated = NSError(domain: AVFoundationErrorDomain, code: AVError.unknown.rawValue)
        let nestedUnrelated = NSError(
            domain: "com.example.export",
            code: 2,
            userInfo: [NSUnderlyingErrorKey: unrelated]
        )

        #expect(AVTimelineExportService.isFileLengthLimitFailure(direct))
        #expect(AVTimelineExportService.isFileLengthLimitFailure(nested))
        #expect(!AVTimelineExportService.isFileLengthLimitFailure(unrelated))
        #expect(!AVTimelineExportService.isFileLengthLimitFailure(nestedUnrelated))
    }

    @Test func exportFailureWithASizeLimitRethrowsTheOriginalError() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        await #expect(throws: (any Error).self) {
            _ = try await AVTimelineExportService(
                mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
            ).export(
                timeline: timeline,
                captions: [],
                captionStyles: CaptionStyleSettings(),
                range: nil,
                target: ExportTarget(megabytes: 10),
                canvas: .defaultCanvas,
                to: missingDirectory.appendingPathComponent("out.mp4")
            )
        }
    }

    @Test func exportReportsProgressThroughToCompletion() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }
        let recorder = ExportProgressRecorder()

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        ).export(
            timeline: timeline,
            captions: [],
            captionStyles: CaptionStyleSettings(),
            range: nil,
            target: .quality,
            canvas: .defaultCanvas,
            to: outputURL,
            progressHandler: { progress in recorder.values.append(progress) }
        )

        #expect(FileManager.default.fileExists(atPath: writtenURL.path))
        #expect(recorder.values.contains(1))
        #expect(recorder.values.allSatisfy { (0...1).contains($0) })
    }

    @Test func exportHonorsTheRequestedRange() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        ).export(
            timeline: timeline,
            captions: [],
            captionStyles: CaptionStyleSettings(),
            range: TimeRange(start: 0.2, duration: 0.5),
            target: .quality,
            canvas: .defaultCanvas,
            to: outputURL
        )

        let duration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(duration.seconds - 0.5) < 0.2)
    }

    @Test func exportRendersTitleOverlays() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))],
            titles: [
                MotionGraphicsTemplate(
                    style: .lowerThird,
                    headline: "Overlay",
                    timelineStart: 0,
                    duration: 0.5
                )
            ]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: outputURL) }

        let writtenURL = try await AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        ).export(
            timeline: timeline,
            captions: [],
            captionStyles: CaptionStyleSettings(),
            range: nil,
            target: .quality,
            canvas: .defaultCanvas,
            to: outputURL
        )

        #expect(FileManager.default.fileExists(atPath: writtenURL.path))
        let duration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(duration.seconds - 1) < 0.3)
    }

    @Test func cancelledExportThrowsCancellation() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie(frameCount: 300)
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 10))]
        )
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer {
            try? FileManager.default.removeItem(at: outputURL)
            try? FileManager.default.removeItem(
                at: outputURL.deletingPathExtension().appendingPathExtension("mov")
            )
        }
        let service = AVTimelineExportService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        )
        let exportTask = Task {
            try await service.export(
                timeline: timeline,
                captions: [],
                captionStyles: CaptionStyleSettings(),
                range: nil,
                target: .quality,
                canvas: CanvasSize(width: 640, height: 480),
                to: outputURL
            )
        }
        try await Task.sleep(for: .milliseconds(50))

        exportTask.cancel()

        await #expect(throws: CancellationError.self) {
            _ = try await exportTask.value
        }
    }
}
