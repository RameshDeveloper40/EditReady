import AVFoundation
import CoreImage
import Foundation

nonisolated struct ColorCorrectionEntry: Sendable {
    let range: TimeRange
    let correction: ColorCorrection
    let lut: CubeLUT?
}

nonisolated struct ClipVideoTransform: Sendable {
    let range: TimeRange
    let preferredTransform: CGAffineTransform
    let naturalSize: CGSize

    var coreImageTransform: CGAffineTransform {
        let flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: naturalSize.height)
        return flip.concatenating(preferredTransform).concatenating(flip)
    }
}

nonisolated enum ColorCorrectionRenderer {
    static func makeEntries(for timeline: Timeline) -> [ColorCorrectionEntry] {
        timeline.clips.enumerated().map { index, clip in
            ColorCorrectionEntry(
                range: timeline.timelineRange(ofClipAt: index),
                correction: clip.colorCorrection,
                lut: clip.lut
            )
        }
    }

    static func correction(at time: Double, in entries: [ColorCorrectionEntry]) -> ColorCorrection {
        entry(at: time, in: entries)?.correction ?? .neutral
    }

    static func entry(at time: Double, in entries: [ColorCorrectionEntry]) -> ColorCorrectionEntry? {
        entries.first { $0.range.contains(time) }
    }

    static func apply(_ correction: ColorCorrection, lut: CubeLUT? = nil, to image: CIImage) -> CIImage {
        guard !correction.isNeutral || lut != nil else { return image }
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
        if let lut, let cubeFilter = CIFilter(name: "CIColorCube") {
            cubeFilter.setValue(output, forKey: kCIInputImageKey)
            cubeFilter.setValue(lut.size, forKey: "inputCubeDimension")
            var floats = lut.colorCubeFloats()
            let cubeData = floats.withUnsafeBytes { Data($0) }
            cubeFilter.setValue(cubeData, forKey: "inputCubeData")
            output = cubeFilter.outputImage ?? output
        }
        return output
    }
}

nonisolated enum ColorVideoComposition {
    static func makeVideoComposition(
        for composition: AVComposition,
        timeline: Timeline,
        canvas: CanvasSize,
        videoTransforms: [ClipVideoTransform] = [],
        animationTool: AVVideoCompositionCoreAnimationTool? = nil
    ) async throws -> AVVideoComposition? {
        let canvasSize = CGSize(width: canvas.width, height: canvas.height)
        let videoTracks = try await composition.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else { return nil }
        var configuration = try await AVVideoComposition.Configuration(for: composition)
        configuration.renderSize = canvasSize
        configuration.customVideoCompositorClass = TimelineVideoCompositor.self
        configuration.animationTool = animationTool
        configuration.instructions = [
            TimelineVideoInstruction(
                timeRange: CMTimeRange(start: .zero, duration: composition.duration),
                sourceTrackIDs: [videoTrack.trackID],
                canvasSize: canvasSize,
                colorEntries: ColorCorrectionRenderer.makeEntries(for: timeline),
                transformEntries: videoTransforms
            )
        ]
        return AVVideoComposition(configuration: configuration)
    }

    static func aspectFit(_ image: CIImage, in canvasSize: CGSize) -> CIImage {
        let blackCanvas = CIImage(color: CIColor.black)
            .cropped(to: CGRect(origin: .zero, size: canvasSize))
        let sourceExtent = image.extent
        guard sourceExtent.width.isFinite,
              sourceExtent.height.isFinite,
              sourceExtent.width > 0,
              sourceExtent.height > 0 else {
            return blackCanvas
        }
        let scale = min(
            canvasSize.width / sourceExtent.width,
            canvasSize.height / sourceExtent.height
        )
        let scaledSize = CGSize(
            width: sourceExtent.width * scale,
            height: sourceExtent.height * scale
        )
        let translation = CGPoint(
            x: (canvasSize.width - scaledSize.width) / 2 - sourceExtent.origin.x * scale,
            y: (canvasSize.height - scaledSize.height) / 2 - sourceExtent.origin.y * scale
        )
        let fitted = image
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: translation.x, y: translation.y))
        return fitted.composited(over: blackCanvas)
    }
}
