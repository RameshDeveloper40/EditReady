import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Testing
@testable import EditReady

@Suite("Timeline video compositor")
@MainActor
struct TimelineVideoCompositorTests {
    @Test func instructionExposesItsSourceTracksAndFlags() {
        let instruction = TimelineVideoInstruction(
            timeRange: CMTimeRange(start: .zero, duration: CMTime(seconds: 2, preferredTimescale: 600)),
            sourceTrackIDs: [3, 7],
            canvasSize: CGSize(width: 640, height: 480),
            colorEntries: []
        )

        #expect(
            instruction.requiredSourceTrackIDs?.compactMap { ($0 as? NSNumber)?.int32Value } == [3, 7]
        )
        #expect(instruction.passthroughTrackID == kCMPersistentTrackID_Invalid)
        #expect(instruction.enablePostProcessing)
        #expect(!instruction.containsTweening)
        #expect(instruction.canvasSize == CGSize(width: 640, height: 480))
        #expect(instruction.colorEntries.isEmpty)
        #expect(instruction.transform(at: 0) == .identity)
    }

    @Test func compositorAdvertisesRGBAPixelBuffers() {
        let compositor = TimelineVideoCompositor()

        let sourceFormat = compositor.sourcePixelBufferAttributes?[
            kCVPixelBufferPixelFormatTypeKey as String
        ] as? UInt32
        let requiredFormat = compositor.requiredPixelBufferAttributesForRenderContext[
            kCVPixelBufferPixelFormatTypeKey as String
        ] as? UInt32

        #expect(sourceFormat == kCVPixelFormatType_32BGRA)
        #expect(requiredFormat == kCVPixelFormatType_32BGRA)
    }

    @Test func cancellingPendingRequestsIsSafe() {
        TimelineVideoCompositor().cancelAllPendingVideoCompositionRequests()
    }

    @Test func compositorErrorsDescribeThemselves() {
        #expect(
            TimelineCompositorError.missingInstruction.errorDescription
                == "The video compositor received an unsupported instruction."
        )
        #expect(
            TimelineCompositorError.missingSourceFrame.errorDescription
                == "The video compositor could not read a source frame."
        )
    }
}
