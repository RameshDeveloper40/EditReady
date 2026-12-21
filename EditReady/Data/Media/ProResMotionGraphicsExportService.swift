import AVFoundation
import CoreVideo
import Foundation
import OSLog

nonisolated enum MotionGraphicsExportError: LocalizedError {
    case noTitles
    case exportUnavailable
    case frameRenderFailed

    var errorDescription: String? {
        switch self {
        case .noTitles: return "Add motion graphics or titles to the timeline before exporting."
        case .exportUnavailable: return "Motion graphics export is unavailable on this Mac."
        case .frameRenderFailed: return "A motion graphics frame could not be rendered."
        }
    }
}

struct ProResMotionGraphicsExportService: MotionGraphicsExportService {
    static let frameRate: Int32 = 30

    private let logger = Logger(subsystem: "EditReady", category: "MotionGraphicsExport")

    func exportMotionGraphics(
        timeline: Timeline,
        canvas: CanvasSize,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL {
        let titles = timeline.titles
        guard !titles.isEmpty else { throw MotionGraphicsExportError.noTitles }
        let duration = titles.map(\.timelineRange.end).max() ?? 0
        guard duration > 0 else { throw MotionGraphicsExportError.noTitles }

        let outputURL = url.deletingPathExtension().appendingPathExtension("mov")
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.proRes4444,
                AVVideoWidthKey: canvas.width,
                AVVideoHeightKey: canvas.height
            ]
        )
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: canvas.width,
                kCVPixelBufferHeightKey as String: canvas.height
            ]
        )
        guard writer.canAdd(input) else { throw MotionGraphicsExportError.exportUnavailable }
        writer.add(input)
        guard writer.startWriting() else {
            throw writer.error ?? MotionGraphicsExportError.exportUnavailable
        }
        writer.startSession(atSourceTime: .zero)

        let frameCount = max(1, Int((duration * Double(Self.frameRate)).rounded(.up)))
        do {
            for frameIndex in 0..<frameCount {
                try Task.checkCancellation()
                while !input.isReadyForMoreMediaData {
                    try await Task.sleep(for: .milliseconds(2))
                    try Task.checkCancellation()
                }
                let frameTime = Double(frameIndex) / Double(Self.frameRate)
                let buffer = try makePixelBuffer(
                    from: adaptor.pixelBufferPool,
                    titles: titles,
                    at: frameTime,
                    canvas: canvas
                )
                let presentationTime = CMTime(value: CMTimeValue(frameIndex), timescale: Self.frameRate)
                guard adaptor.append(buffer, withPresentationTime: presentationTime) else {
                    throw writer.error ?? MotionGraphicsExportError.frameRenderFailed
                }
                progressHandler?(Double(frameIndex + 1) / Double(frameCount))
            }
            input.markAsFinished()
            await finishWriting(writer)
            guard writer.status == .completed else {
                throw writer.error ?? MotionGraphicsExportError.exportUnavailable
            }
        } catch {
            input.markAsFinished()
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: outputURL)
            logger.error("Motion graphics export failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
        progressHandler?(1)
        return outputURL
    }

    private func finishWriting(_ writer: AVAssetWriter) async {
        await withCheckedContinuation { continuation in
            writer.finishWriting { continuation.resume() }
        }
    }

    private func makePixelBuffer(
        from pool: CVPixelBufferPool?,
        titles: [MotionGraphicsTemplate],
        at time: Double,
        canvas: CanvasSize
    ) throws -> CVPixelBuffer {
        guard let pool else { throw MotionGraphicsExportError.frameRenderFailed }
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        guard status == kCVReturnSuccess, let buffer else {
            throw MotionGraphicsExportError.frameRenderFailed
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer),
              let context = CGContext(
                data: baseAddress,
                width: canvas.width,
                height: canvas.height,
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else {
            throw MotionGraphicsExportError.frameRenderFailed
        }
        MotionGraphicsFrameRenderer.draw(
            titles: titles,
            at: time,
            in: context,
            size: CGSize(width: canvas.width, height: canvas.height)
        )
        return buffer
    }
}
