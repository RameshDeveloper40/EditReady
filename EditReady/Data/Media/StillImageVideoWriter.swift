import AppKit
import AVFoundation
import CoreVideo
import Foundation

nonisolated enum StillImageError: LocalizedError, Equatable {
    case unreadableImage
    case writerSetupFailed
    case writingFailed

    var errorDescription: String? {
        switch self {
        case .unreadableImage:
            return "The generated image could not be read."
        case .writerSetupFailed:
            return "The still clip could not be prepared."
        case .writingFailed:
            return "The still clip could not be written."
        }
    }
}

nonisolated struct StillImageVideoWriter: StillImageMaterializer {
    private let outputDirectory: URL
    private let defaultDuration: Double

    init(
        outputDirectory: URL,
        defaultDuration: Double = 5
    ) {
        self.outputDirectory = outputDirectory
        self.defaultDuration = defaultDuration
    }

    func materialize(imageURL: URL, duration: Double) async throws -> URL {
        guard let image = NSImage(contentsOf: imageURL),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw StillImageError.unreadableImage
        }
        let width = max(2, cgImage.width - cgImage.width % 2)
        let height = max(2, cgImage.height - cgImage.height % 2)
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let outputURL = outputDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height
            ]
        )
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )
        writer.add(input)
        guard writer.startWriting() else {
            throw writer.error ?? StillImageError.writerSetupFailed
        }
        writer.startSession(atSourceTime: .zero)
        let pixelBuffer = try makePixelBuffer(from: cgImage, width: width, height: height)
        guard adaptor.append(pixelBuffer, withPresentationTime: .zero) else {
            throw writer.error ?? StillImageError.writingFailed
        }
        input.markAsFinished()
        let clipDuration = duration > 0 ? duration : defaultDuration
        writer.endSession(atSourceTime: CMTime(seconds: clipDuration, preferredTimescale: 600))
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? StillImageError.writingFailed
        }
        return outputURL
    }

    private func makePixelBuffer(from cgImage: CGImage, width: Int, height: Int) throws -> CVPixelBuffer {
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
            throw StillImageError.writerSetupFailed
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(pixelBuffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            throw StillImageError.writerSetupFailed
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixelBuffer
    }
}
