import AVFoundation
import CoreImage
import Foundation

nonisolated struct ColorCorrectionEntry: Sendable {
    let range: TimeRange
    let correction: ColorCorrection
}

nonisolated enum ColorCorrectionRenderer {
    static func makeEntries(for timeline: Timeline) -> [ColorCorrectionEntry] {
        timeline.clips.enumerated().map { index, clip in
            ColorCorrectionEntry(
                range: timeline.timelineRange(ofClipAt: index),
                correction: clip.colorCorrection
            )
        }
    }

    static func correction(at time: Double, in entries: [ColorCorrectionEntry]) -> ColorCorrection {
        entries.first { $0.range.contains(time) }?.correction ?? .neutral
    }

    static func apply(_ correction: ColorCorrection, to image: CIImage) -> CIImage {
        guard !correction.isNeutral else { return image }
        var output = image
        if correction.exposure != 0, let exposureFilter = CIFilter(name: "CIExposureAdjust") {
            exposureFilter.setValue(output, forKey: kCIInputImageKey)
            exposureFilter.setValue(correction.exposure, forKey: kCIInputEVKey)
            output = exposureFilter.outputImage ?? output
        }
        if correction.temperature != 0, let temperatureFilter = CIFilter(name: "CITemperatureAndTint") {
            temperatureFilter.setValue(output, forKey: kCIInputImageKey)
            temperatureFilter.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
            temperatureFilter.setValue(
                CIVector(x: correction.targetNeutralTemperature, y: 0),
                forKey: "inputTargetNeutral"
            )
            output = temperatureFilter.outputImage ?? output
        }
        if correction.contrast != 1 || correction.saturation != 1,
           let controls = CIFilter(name: "CIColorControls") {
            controls.setValue(output, forKey: kCIInputImageKey)
            controls.setValue(correction.contrast, forKey: kCIInputContrastKey)
            controls.setValue(correction.saturation, forKey: kCIInputSaturationKey)
            output = controls.outputImage ?? output
        }
        return output
    }
}

nonisolated enum ColorVideoComposition {
    static func makeVideoComposition(
        for composition: AVComposition,
        timeline: Timeline
    ) async throws -> AVMutableVideoComposition? {
        let entries = ColorCorrectionRenderer.makeEntries(for: timeline)
        guard entries.contains(where: { !$0.correction.isNeutral }) else { return nil }
        return try await AVMutableVideoComposition.videoComposition(
            with: composition
        ) { request in
            let correction = ColorCorrectionRenderer.correction(
                at: request.compositionTime.seconds,
                in: entries
            )
            let output = ColorCorrectionRenderer.apply(correction, to: request.sourceImage)
            request.finish(with: output, context: nil)
        }
    }
}
