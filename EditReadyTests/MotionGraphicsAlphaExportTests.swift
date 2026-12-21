import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Testing
@testable import EditReady

final class StubMotionGraphicsExportService: MotionGraphicsExportService {
    var exportedTimelines: [Timeline] = []
    var exportedCanvases: [CanvasSize] = []
    var exportedURLs: [URL] = []
    var error: Error?

    @MainActor
    func exportMotionGraphics(
        timeline: Timeline,
        canvas: CanvasSize,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL {
        if let error { throw error }
        exportedTimelines.append(timeline)
        exportedCanvases.append(canvas)
        exportedURLs.append(url)
        progressHandler?(1)
        return url
    }
}

@Suite("Motion graphics alpha export")
@MainActor
struct MotionGraphicsAlphaExportTests {
    private let canvas = CanvasSize(width: 320, height: 180)

    @Test func jobRoundTripsKindThroughCodable() throws {
        let job = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Graphics.mov"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: canvas,
            captionStyles: CaptionStyleSettings(),
            kind: .motionGraphicsAlpha
        )

        let decoded = try JSONDecoder().decode(ExportJob.self, from: JSONEncoder().encode(job))

        #expect(decoded == job)
        #expect(decoded.kind == .motionGraphicsAlpha)
    }

    @Test func legacyJobWithoutKindDecodesAsVideo() throws {
        let job = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Legacy.mp4"),
            includeCaptions: true,
            targetMegabytes: 25,
            range: TimeRange(start: 1, duration: 2),
            canvas: canvas,
            captionStyles: CaptionStyleSettings()
        )
        let encoded = try JSONEncoder().encode(job)
        var object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "kind")

        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(ExportJob.self, from: legacyData)

        #expect(decoded.kind == .video)
        #expect(decoded.id == job.id)
    }

    @Test func retryKeepsKind() {
        let job = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Graphics.mov"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: canvas,
            captionStyles: CaptionStyleSettings(),
            kind: .motionGraphicsAlpha
        )

        let retry = ExportQueue().makeRetry(of: job)

        #expect(retry.kind == .motionGraphicsAlpha)
    }

    @Test func frameKeepsBackgroundTransparentAndDrawsTitle() throws {
        let title = MotionGraphicsTemplate(
            style: .lowerThird,
            headline: "Alpha",
            subheadline: "Frame",
            accentColor: RGBAColor(red: 1, green: 0, blue: 0),
            textColor: .white,
            timelineStart: 1,
            duration: 2
        )
        let (pixels, width) = try renderFrame(titles: [title], at: 1.5)
        let frames = MotionGraphicsLayout.frames(for: .lowerThird, in: CGSize(width: canvas.width, height: canvas.height))

        #expect(alpha(of: CGPoint(x: 1, y: 1), pixels: pixels, width: width, height: canvas.height) == 0)
        let barCenter = CGPoint(x: frames.accentBar.midX, y: frames.accentBar.midY)
        #expect(alpha(of: barCenter, pixels: pixels, width: width, height: canvas.height) > 200)
    }

    @Test func frameOutsideTitleWindowStaysEmpty() throws {
        let title = MotionGraphicsTemplate(
            style: .title,
            headline: "Later",
            timelineStart: 5,
            duration: 1
        )
        let (pixels, width) = try renderFrame(titles: [title], at: 0)
        let frames = MotionGraphicsLayout.frames(for: .title, in: CGSize(width: canvas.width, height: canvas.height))
        let barCenter = CGPoint(x: frames.accentBar.midX, y: frames.accentBar.midY)

        #expect(alpha(of: barCenter, pixels: pixels, width: width, height: canvas.height) == 0)
    }

    @Test func titleOpacityFadesInAndOut() {
        let title = MotionGraphicsTemplate(
            style: .title,
            timelineStart: 0,
            duration: 2
        )

        #expect(MotionGraphicsFrameRenderer.opacity(for: title, at: 0) == 0)
        #expect(MotionGraphicsFrameRenderer.opacity(for: title, at: 1) == 1)
        #expect(MotionGraphicsFrameRenderer.opacity(for: title, at: 2) == 0)
        #expect(MotionGraphicsFrameRenderer.opacity(for: title, at: 2.5) == 0)
    }

    @Test func emptyTimelineThrowsNoTitles() async {
        await #expect(throws: MotionGraphicsExportError.self) {
            try await ProResMotionGraphicsExportService().exportMotionGraphics(
                timeline: Timeline(),
                canvas: canvas,
                to: FileManager.default.temporaryDirectory.appendingPathComponent("Empty.mov")
            )
        }
    }

    @Test func proRes4444ExportReimportsWithAlpha() async throws {
        let title = MotionGraphicsTemplate(
            style: .lowerThird,
            headline: "Alpha",
            subheadline: "Reimport",
            accentColor: RGBAColor(red: 1, green: 0, blue: 0),
            textColor: .white,
            timelineStart: 0,
            duration: 0.5
        )
        let timeline = Timeline(titles: [title])
        let requestedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let writtenURL = try await ProResMotionGraphicsExportService().exportMotionGraphics(
            timeline: timeline,
            canvas: canvas,
            to: requestedURL
        )
        defer { try? FileManager.default.removeItem(at: writtenURL) }

        #expect(writtenURL.pathExtension == "mov")
        let asset = AVURLAsset(url: writtenURL)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        #expect(tracks.count == 1)
        let track = try #require(tracks.first)
        let format = try #require(try await track.load(.formatDescriptions).first)
        #expect(CMFormatDescriptionGetMediaSubType(format) == fourCC("ap4h"))
        #expect(try await track.load(.naturalSize) == CGSize(width: canvas.width, height: canvas.height))
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - 0.5) < 0.1)

        let pixelBuffer = try firstDecodedFrame(of: asset, track: track, at: 0.25)
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let base = try #require(CVPixelBufferGetBaseAddress(pixelBuffer))
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let frames = MotionGraphicsLayout.frames(for: .lowerThird, in: CGSize(width: canvas.width, height: canvas.height))

        #expect(alpha(pixels: base, bytesPerRow: bytesPerRow, at: CGPoint(x: 1, y: 1), height: height) == 0)
        let barCenter = CGPoint(x: frames.accentBar.midX, y: frames.accentBar.midY)
        #expect(alpha(pixels: base, bytesPerRow: bytesPerRow, at: barCenter, height: height) > 200)
        #expect(width == canvas.width)
    }

    @Test func viewModelEnqueuesMotionGraphicsJob() async {
        let harness = TestHarness()
        harness.timelineRepository.timeline = Timeline(
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 2)]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let destination = URL(fileURLWithPath: "/tmp/Graphics.mov")

        await viewModel.enqueueMotionGraphicsExport(to: destination)

        #expect(viewModel.exportQueue.jobs.first?.kind == .motionGraphicsAlpha)
        #expect(harness.motionGraphicsExportService.exportedURLs == [destination])
        viewModel.tearDown()
    }

    @Test func viewModelRefusesMotionGraphicsExportWithoutTitles() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.enqueueMotionGraphicsExport(to: URL(fileURLWithPath: "/tmp/Graphics.mov"))

        #expect(viewModel.exportQueue.jobs.isEmpty)
        #expect(harness.motionGraphicsExportService.exportedURLs.isEmpty)
        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    private func renderFrame(
        titles: [MotionGraphicsTemplate],
        at time: Double
    ) throws -> (pixels: [UInt8], width: Int) {
        var pixels = [UInt8](repeating: 0, count: canvas.width * canvas.height * 4)
        let context = try #require(
            CGContext(
                data: &pixels,
                width: canvas.width,
                height: canvas.height,
                bitsPerComponent: 8,
                bytesPerRow: canvas.width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            )
        )

        MotionGraphicsFrameRenderer.draw(
            titles: titles,
            at: time,
            in: context,
            size: CGSize(width: canvas.width, height: canvas.height)
        )
        return (pixels, canvas.width)
    }

    private func alpha(of point: CGPoint, pixels: [UInt8], width: Int, height: Int) -> UInt8 {
        let row = min(max(height - 1 - Int(point.y), 0), height - 1)
        let index = (row * width + Int(point.x)) * 4
        guard index >= 0, index + 3 < pixels.count else { return 0 }
        return pixels[index + 3]
    }

    private func alpha(pixels: UnsafeRawPointer, bytesPerRow: Int, at point: CGPoint, height: Int) -> UInt8 {
        let row = min(max(height - 1 - Int(point.y), 0), height - 1)
        let byte = UnsafeRawPointer(pixels.advanced(by: row * bytesPerRow + Int(point.x) * 4 + 3))
        return byte.load(as: UInt8.self)
    }

    private func fourCC(_ string: String) -> FourCharCode {
        string.utf8.reduce(0) { $0 << 8 + FourCharCode($1) }
    }

    private func firstDecodedFrame(of asset: AVURLAsset, track: AVAssetTrack, at time: Double) throws -> CVPixelBuffer {
        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: time, preferredTimescale: 600),
            duration: .positiveInfinity
        )
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
        )
        #expect(reader.canAdd(output))
        reader.add(output)
        #expect(reader.startReading())
        let sample = try #require(output.copyNextSampleBuffer())
        return try #require(CMSampleBufferGetImageBuffer(sample))
    }
}
