import Foundation

nonisolated struct ColorStatistics: Equatable, Sendable {
    var meanRed: Double
    var meanGreen: Double
    var meanBlue: Double
    /// Normalized luminance histogram buckets (counts divided by pixel
    /// total, each clamped to 0...1). Empty when no scope was sampled.
    var luminanceHistogram: [Double]

    init(
        meanRed: Double,
        meanGreen: Double,
        meanBlue: Double,
        luminanceHistogram: [Double] = []
    ) {
        self.meanRed = min(max(meanRed, 0), 1)
        self.meanGreen = min(max(meanGreen, 0), 1)
        self.meanBlue = min(max(meanBlue, 0), 1)
        self.luminanceHistogram = luminanceHistogram.map { min(max($0, 0), 1) }
    }

    var luma: Double {
        0.299 * meanRed + 0.587 * meanGreen + 0.114 * meanBlue
    }

    var warmth: Double {
        meanRed - meanBlue
    }

    var saturation: Double {
        let highest = max(meanRed, meanGreen, meanBlue)
        let lowest = min(meanRed, meanGreen, meanBlue)
        return highest > 0.001 ? (highest - lowest) / highest : 0
    }
}

nonisolated struct ComputeColorMatchUseCase {
    func execute(reference: ColorStatistics, target: ColorStatistics) -> ColorCorrection {
        let exposure = target.luma > 0.001 ? log2(reference.luma / target.luma) : 0
        let temperature = (reference.warmth - target.warmth) * 100
        let saturation = target.saturation > 0.001
            ? reference.saturation / target.saturation
            : 1
        return ColorCorrection(
            exposure: exposure,
            contrast: 1,
            saturation: saturation,
            temperature: temperature
        )
    }
}
