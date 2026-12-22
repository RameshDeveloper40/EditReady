import AVFoundation
import Foundation
import Testing
@testable import EditReady

@Suite("Export target")
struct ExportTargetTests {
    @Test func qualityHasNoLimit() {
        #expect(ExportTarget.quality.fileLengthLimit == nil)
        #expect(ExportTarget.quality.label == "Best quality")
    }

    @Test func megabytesBecomeByteLimit() {
        let target = ExportTarget(megabytes: 25)
        let expected: Int64 = 25 * 1024 * 1024
        #expect(target.fileLengthLimit == expected, "actual \(String(describing: target.fileLengthLimit))")
        #expect(target.label == "Max 25 MB")
    }

    @Test func nonPositiveFallsBackToQuality() {
        #expect(ExportTarget(megabytes: 0) == .quality)
        #expect(ExportTarget(megabytes: -5) == .quality)
    }

    @Test func onlyFileLengthErrorsTriggerUnlimitedRetry() {
        let limitError = NSError(
            domain: AVFoundationErrorDomain,
            code: AVError.maximumFileSizeReached.rawValue
        )
        #expect(AVTimelineExportService.isFileLengthLimitFailure(limitError))
        #expect(
            !AVTimelineExportService.isFileLengthLimitFailure(
                NSError(domain: AVFoundationErrorDomain, code: AVError.exportFailed.rawValue)
            )
        )
        #expect(!AVTimelineExportService.isFileLengthLimitFailure(CancellationError()))
        let wrapped = NSError(
            domain: "Wrapped",
            code: 1,
            userInfo: [NSUnderlyingErrorKey: limitError]
        )
        #expect(AVTimelineExportService.isFileLengthLimitFailure(wrapped))
    }
}

@Suite("Export target editor flow")
@MainActor
struct ExportTargetEditorFlowTests {
    @Test func exportPassesTargetToService() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 5, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 5)
                )
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.exportTargetMegabytes = 25

        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))

        #expect(harness.exportService.exportedTargets.last?.megabytes == 25)
        viewModel.tearDown()
    }

    @Test func oversizedExportIsReported() async throws {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 5))]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.exportTargetMegabytes = 1
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(count: 2 * 1024 * 1024).write(to: url)

        await viewModel.exportVideo(to: url)

        #expect(viewModel.noticeMessage?.contains("larger than the 1 MB maximum") == true)
        viewModel.tearDown()
    }

    @Test func realExportHonorsTargetSize() async throws {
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
            captionStyles: CaptionStyleSettings(), range: nil,
            target: ExportTarget(megabytes: 5),
            canvas: .defaultCanvas,
            to: outputURL
        )

        let size = try FileManager.default.attributesOfItem(atPath: writtenURL.path)[.size] as? Int64 ?? 0
        #expect(size > 0)
        #expect(size <= 5 * 1024 * 1024)
        let duration = try await AVURLAsset(url: writtenURL).load(.duration)
        #expect(abs(duration.seconds - 1) < 0.3)
    }
}
