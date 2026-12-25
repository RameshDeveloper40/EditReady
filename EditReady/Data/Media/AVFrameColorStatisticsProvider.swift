import AVFoundation
import CoreImage
import Foundation

struct AVFrameColorStatisticsProvider: FrameColorStatisticsProviding {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func statistics(for assetID: UUID, at seconds: Double) async throws -> ColorStatistics {
        let url = try await mediaLibrary.url(for: assetID)
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        return try await Self.sample(at: url, seconds: seconds)
    }

    @concurrent
    nonisolated private static func sample(at url: URL, seconds: Double) async throws -> ColorStatistics {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: 64, height: 64)
        let image = try await generator.image(
            at: CMTime(seconds: seconds, preferredTimescale: 600)
        ).image
        let ciImage = CIImage(cgImage: image)
        let average = ciImage.applyingFilter(
            "CIAreaAverage",
            parameters: [kCIInputExtentKey: CIVector(cgRect: ciImage.extent)]
        )
        var bitmap = [UInt8](repeating: 0, count: 4)
        CIContext().render(
            average,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        return ColorStatistics(
            meanRed: Double(bitmap[0]) / 255,
            meanGreen: Double(bitmap[1]) / 255,
            meanBlue: Double(bitmap[2]) / 255,
            luminanceHistogram: luminanceHistogram(of: ciImage)
        )
    }

    nonisolated private static func luminanceHistogram(of ciImage: CIImage) -> [Double] {
        let bucketCount = 32
        let width = Int(ciImage.extent.width.rounded())
        let height = Int(ciImage.extent.height.rounded())
        guard width > 0, height > 0 else { return [] }
        let normalized = ciImage.transformed(by: CGAffineTransform(
            translationX: -ciImage.extent.origin.x,
            y: -ciImage.extent.origin.y
        ))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        CIContext().render(
            normalized,
            toBitmap: &pixels,
            rowBytes: width * 4,
            bounds: CGRect(x: 0, y: 0, width: width, height: height),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        var buckets = [Int](repeating: 0, count: bucketCount)
        var total = 0
        for pixelIndex in stride(from: 0, to: pixels.count, by: 4) {
            let luma = 0.299 * Double(pixels[pixelIndex])
                + 0.587 * Double(pixels[pixelIndex + 1])
                + 0.114 * Double(pixels[pixelIndex + 2])
            let bucket = min(Int(luma / 255 * Double(bucketCount)), bucketCount - 1)
            buckets[bucket] += 1
            total += 1
        }
        guard total > 0 else { return [] }
        return buckets.map { Double($0) / Double(total) }
    }
}
