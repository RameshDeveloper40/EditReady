import AVFoundation
import CoreGraphics
import Foundation
import Testing
@testable import EditReady

@Suite("Source video transforms")
@MainActor
struct SourceVideoTransformTests {
    @Test func portraitTransformRotatesIntoPortraitExtent() {
        let naturalSize = CGSize(width: 1920, height: 1080)
        let portraitTransform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        let entry = ClipVideoTransform(
            range: TimeRange(start: 0, duration: 1),
            preferredTransform: portraitTransform,
            naturalSize: naturalSize
        )

        let extent = CGRect(origin: .zero, size: naturalSize)
            .applying(entry.coreImageTransform)

        #expect(extent.width == 1080)
        #expect(extent.height == 1920)
    }

    @Test func clockwiseRotationMovesTopLeftToTopRight() {
        let naturalSize = CGSize(width: 1920, height: 1080)
        let clockwise = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        let entry = ClipVideoTransform(
            range: TimeRange(start: 0, duration: 1),
            preferredTransform: clockwise,
            naturalSize: naturalSize
        )
        let topLeftInCoreImage = CGPoint(x: 0, y: naturalSize.height)

        let mapped = topLeftInCoreImage.applying(entry.coreImageTransform)
        let extent = CGRect(origin: .zero, size: naturalSize)
            .applying(entry.coreImageTransform)

        #expect(abs(mapped.x - extent.maxX) < 0.001)
        #expect(abs(mapped.y - extent.maxY) < 0.001)
    }

    @Test func instructionSelectsTransformForCurrentTime() {
        let first = ClipVideoTransform(
            range: TimeRange(start: 0, duration: 2),
            preferredTransform: .identity,
            naturalSize: CGSize(width: 320, height: 240)
        )
        let second = ClipVideoTransform(
            range: TimeRange(start: 2, duration: 2),
            preferredTransform: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 240, ty: 0),
            naturalSize: CGSize(width: 320, height: 240)
        )
        let instruction = TimelineVideoInstruction(
            timeRange: CMTimeRange(start: .zero, duration: CMTime(seconds: 4, preferredTimescale: 600)),
            sourceTrackIDs: [1],
            canvasSize: CGSize(width: 1920, height: 1080),
            colorEntries: [],
            transformEntries: [first, second]
        )

        #expect(instruction.transform(at: 1) == .identity)
        #expect(instruction.transform(at: 3) == second.coreImageTransform)
        #expect(instruction.transform(at: 10) == .identity)
    }

    @Test func rotatedClipExportsUpright() async throws {
        let sourceURL = try await OrientedMovieFactory.makeMovie(
            transform: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 240, ty: 0)
        )
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let canvas = CanvasSize(width: 240, height: 320)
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
            canvas: canvas,
            to: outputURL
        )

        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: writtenURL))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(
            at: CMTime(seconds: 0.5, preferredTimescale: 600)
        )

        let topLeft = OrientedMovieFactory.color(in: image, at: CGPoint(x: 0.2, y: 0.2))
        let topRight = OrientedMovieFactory.color(in: image, at: CGPoint(x: 0.8, y: 0.2))
        #expect(topRight.green > 150)
        #expect(topLeft.red > 150)
        #expect(topLeft.green < 100)
    }
}

@MainActor
private enum OrientedMovieFactory {
    static func makeMovie(
        transform: CGAffineTransform,
        frameCount: Int = 30
    ) async throws -> URL {
        let width = 320
        let height = 240
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height
            ]
        )
        input.transform = transform
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )
        writer.add(input)
        guard writer.startWriting() else { throw OrientedMovieError.writeFailed }
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<frameCount {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            guard adaptor.append(
                try makePixelBuffer(width: width, height: height),
                withPresentationTime: CMTime(value: Int64(frame), timescale: 30)
            ) else {
                throw writer.error ?? OrientedMovieError.writeFailed
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? OrientedMovieError.writeFailed
        }
        return url
    }

    static func color(
        in image: CGImage,
        at normalizedPoint: CGPoint
    ) -> (red: Int, green: Int, blue: Int) {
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
        ) else { return (0, 0, 0) }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let x = min(width - 1, max(0, Int(normalizedPoint.x * CGFloat(width))))
        let y = min(height - 1, max(0, Int(normalizedPoint.y * CGFloat(height))))
        let offset = y * width * 4 + x * 4
        return (Int(pixels[offset]), Int(pixels[offset + 1]), Int(pixels[offset + 2]))
    }

    private static func makePixelBuffer(width: Int, height: Int) throws -> CVPixelBuffer {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            nil,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer else {
            throw OrientedMovieError.writeFailed
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            throw OrientedMovieError.writeFailed
        }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let pointer = baseAddress.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * 4
                let isTopLeftQuadrant = x < width / 2 && y < height / 2
                let red: UInt8 = isTopLeftQuadrant ? 0 : 255
                let green: UInt8 = isTopLeftQuadrant ? 255 : 0
                pointer[offset] = 0
                pointer[offset + 1] = green
                pointer[offset + 2] = red
                pointer[offset + 3] = 255
            }
        }
        return pixelBuffer
    }
}

private enum OrientedMovieError: Error {
    case writeFailed
}
