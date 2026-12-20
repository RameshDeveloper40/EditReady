import AVFoundation
import CoreImage
import Foundation

struct AVSceneDetectionService: SceneDetectionService {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func detectSceneCuts(in assetID: UUID) async throws -> [Double] {
        let url = try await mediaLibrary.url(for: assetID)
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        return try await Self.sampleCuts(
            in: url,
            samplesPerSecond: 4,
            cutThreshold: 0.12
        )
    }

    @concurrent
    nonisolated private static func sampleCuts(
        in url: URL,
        samplesPerSecond: Double,
        cutThreshold: Double
    ) async throws -> [Double] {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration > 0 else { return [] }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: 64, height: 64)

        let sampleCount = max(2, Int(duration * samplesPerSecond))
        let sampleSpacing = duration / Double(sampleCount)
        let context = CIContext()
        var previousColor: AverageColor?
        var cuts: [Double] = []
        for index in 0..<sampleCount {
            try Task.checkCancellation()
            let time = sampleSpacing * Double(index)
            let image = try await generator.image(
                at: CMTime(seconds: time, preferredTimescale: 600)
            ).image
            let color = averageColor(of: CIImage(cgImage: image), context: context)
            if let previousColor, previousColor.distance(to: color) > cutThreshold {
                cuts.append(time - sampleSpacing / 2)
            }
            previousColor = color
        }
        return cuts
    }

    nonisolated private static func averageColor(of image: CIImage, context: CIContext) -> AverageColor {
        let extent = image.extent
        guard !extent.isEmpty else { return AverageColor(red: 0, green: 0, blue: 0) }
        let average = image.applyingFilter(
            "CIAreaAverage",
            parameters: [kCIInputExtentKey: CIVector(cgRect: extent)]
        )
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(
            average,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        return AverageColor(
            red: Double(bitmap[0]) / 255,
            green: Double(bitmap[1]) / 255,
            blue: Double(bitmap[2]) / 255
        )
    }
}

private nonisolated struct AverageColor {
    let red: Double
    let green: Double
    let blue: Double

    func distance(to other: AverageColor) -> Double {
        let redDelta = red - other.red
        let greenDelta = green - other.green
        let blueDelta = blue - other.blue
        return (redDelta * redDelta + greenDelta * greenDelta + blueDelta * blueDelta).squareRoot()
    }
}
