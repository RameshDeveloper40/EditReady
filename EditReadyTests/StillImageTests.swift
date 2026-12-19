import AppKit
import AVFoundation
import Testing
@testable import EditReady

@Suite("Still image materialization")
@MainActor
struct StillImageMaterializationTests {
    @Test func writesPlayableStillMovie() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let imageURL = directory.appendingPathComponent("still.png")
        try makePNG(width: 64, height: 48).write(to: imageURL)

        let writer = StillImageVideoWriter(outputDirectory: directory)
        let movieURL = try await writer.materialize(imageURL: imageURL, duration: 2)

        let asset = AVURLAsset(url: movieURL)
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - 2) < 0.4)
        let videoTrack = try await asset.loadTracks(withMediaType: .video).first
        let size = try await videoTrack?.load(.naturalSize)
        #expect(size?.width == 64)
        #expect(size?.height == 48)
    }

    @Test func unreadableImageThrows() async {
        let writer = StillImageVideoWriter(outputDirectory: FileManager.default.temporaryDirectory)
        await #expect(throws: StillImageError.unreadableImage) {
            _ = try await writer.materialize(
                imageURL: URL(fileURLWithPath: "/tmp/\(UUID().uuidString).png"),
                duration: 2
            )
        }
    }

    private func makePNG(width: Int, height: Int) throws -> Data {
        guard let representation = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw StillImageError.writerSetupFailed
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: representation)
        NSColor.systemOrange.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        NSGraphicsContext.restoreGraphicsState()
        guard let data = representation.representation(using: .png, properties: [:]) else {
            throw StillImageError.writerSetupFailed
        }
        return data
    }
}
