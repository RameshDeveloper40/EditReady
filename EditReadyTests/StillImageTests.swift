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

    @Test func stillImageErrorsExplainThemselves() {
        #expect(StillImageError.unreadableImage.errorDescription == "The generated image could not be read.")
        #expect(StillImageError.writerSetupFailed.errorDescription == "The still clip could not be prepared.")
        #expect(StillImageError.writingFailed.errorDescription == "The still clip could not be written.")
    }

    @Test func oddSizedImageIsCroppedToEvenDimensions() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let imageURL = directory.appendingPathComponent("odd.png")
        try makePNG(width: 63, height: 47).write(to: imageURL)

        let movieURL = try await StillImageVideoWriter(outputDirectory: directory)
            .materialize(imageURL: imageURL, duration: 1)

        let track = try await AVURLAsset(url: movieURL).loadTracks(withMediaType: .video).first
        #expect(try await track?.load(.naturalSize) == CGSize(width: 62, height: 46))
    }

    @Test func nonPositiveDurationUsesTheDefault() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let imageURL = directory.appendingPathComponent("still.png")
        try makePNG(width: 32, height: 24).write(to: imageURL)

        let movieURL = try await StillImageVideoWriter(outputDirectory: directory, defaultDuration: 1)
            .materialize(imageURL: imageURL, duration: 0)

        let duration = try await AVURLAsset(url: movieURL).load(.duration)
        #expect(abs(duration.seconds - 1) < 0.3)
    }

    @Test func missingOutputDirectoryIsCreated() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("nested")
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        let imageURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: imageURL) }
        try makePNG(width: 16, height: 16).write(to: imageURL)

        let movieURL = try await StillImageVideoWriter(outputDirectory: directory)
            .materialize(imageURL: imageURL, duration: 1)

        #expect(FileManager.default.fileExists(atPath: movieURL.path))
        #expect(movieURL.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL)
    }

    @Test func unwritableOutputDirectoryThrows() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let blocker = directory.appendingPathComponent("blocker")
        try Data("file".utf8).write(to: blocker)
        let imageURL = directory.appendingPathComponent("still.png")
        try makePNG(width: 16, height: 16).write(to: imageURL)

        await #expect(throws: (any Error).self) {
            _ = try await StillImageVideoWriter(outputDirectory: blocker.appendingPathComponent("out"))
                .materialize(imageURL: imageURL, duration: 1)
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
