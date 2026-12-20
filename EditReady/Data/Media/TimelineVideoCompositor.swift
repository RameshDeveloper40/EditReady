import AVFoundation
import CoreImage
import Foundation

nonisolated enum TimelineCompositorError: LocalizedError {
    case missingInstruction
    case missingSourceFrame

    var errorDescription: String? {
        switch self {
        case .missingInstruction:
            return "The video compositor received an unsupported instruction."
        case .missingSourceFrame:
            return "The video compositor could not read a source frame."
        }
    }
}

nonisolated final class TimelineVideoInstruction: NSObject, AVVideoCompositionInstructionProtocol {
    let timeRange: CMTimeRange
    let enablePostProcessing = true
    let containsTweening = false
    let passthroughTrackID: CMPersistentTrackID = kCMPersistentTrackID_Invalid
    let canvasSize: CGSize
    let colorEntries: [ColorCorrectionEntry]
    private let sourceTrackIDs: [CMPersistentTrackID]

    var requiredSourceTrackIDs: [NSValue]? {
        sourceTrackIDs.map { NSNumber(value: $0) }
    }

    init(
        timeRange: CMTimeRange,
        sourceTrackIDs: [CMPersistentTrackID],
        canvasSize: CGSize,
        colorEntries: [ColorCorrectionEntry]
    ) {
        self.timeRange = timeRange
        self.sourceTrackIDs = sourceTrackIDs
        self.canvasSize = canvasSize
        self.colorEntries = colorEntries
    }
}

nonisolated final class TimelineVideoCompositor: NSObject, AVVideoCompositing {
    let sourcePixelBufferAttributes: [String: any Sendable]? = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]
    let requiredPixelBufferAttributesForRenderContext: [String: any Sendable] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]

    private let ciContext = CIContext()

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {}

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        guard let instruction = request.videoCompositionInstruction as? TimelineVideoInstruction,
              let sourceTrackID = instruction.requiredSourceTrackIDs?.first,
              let sourceBuffer = request.sourceReadOnlyPixelBuffer(
                byTrackID: CMPersistentTrackID(truncating: sourceTrackID as? NSNumber ?? 0)
              ) else {
            request.finish(with: TimelineCompositorError.missingSourceFrame)
            return
        }
        let destination: CVMutablePixelBuffer
        do {
            destination = try request.renderContext.makeMutablePixelBuffer()
        } catch {
            request.finish(with: error)
            return
        }
        let correction = ColorCorrectionRenderer.correction(
            at: request.compositionTime.seconds,
            in: instruction.colorEntries
        )
        let canvasRect = CGRect(origin: .zero, size: instruction.canvasSize)
        sourceBuffer.withUnsafeBuffer { sourcePixelBuffer in
            destination.withUnsafeBuffer { destinationPixelBuffer in
                let corrected = ColorCorrectionRenderer.apply(
                    correction,
                    to: CIImage(cvPixelBuffer: sourcePixelBuffer)
                )
                let fitted = ColorVideoComposition.aspectFit(corrected, in: instruction.canvasSize)
                ciContext.render(
                    fitted,
                    to: destinationPixelBuffer,
                    bounds: canvasRect,
                    colorSpace: CGColorSpaceCreateDeviceRGB()
                )
            }
        }
        request.finish(withComposedPixelBuffer: CVReadOnlyPixelBuffer(destination))
    }

    func cancelAllPendingVideoCompositionRequests() {}
}
