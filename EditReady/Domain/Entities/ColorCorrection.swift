import Foundation

nonisolated struct ColorCorrection: Equatable, Codable, Sendable {
    static let exposureRange = -2.0...2.0
    static let contrastRange = 0.0...2.0
    static let saturationRange = 0.0...2.0
    static let temperatureRange = -100.0...100.0

    var exposure: Double
    var contrast: Double
    var saturation: Double
    var temperature: Double

    init(
        exposure: Double = 0,
        contrast: Double = 1,
        saturation: Double = 1,
        temperature: Double = 0
    ) {
        self.exposure = exposure.clamped(to: Self.exposureRange)
        self.contrast = contrast.clamped(to: Self.contrastRange)
        self.saturation = saturation.clamped(to: Self.saturationRange)
        self.temperature = temperature.clamped(to: Self.temperatureRange)
    }

    static let neutral = ColorCorrection()

    var isNeutral: Bool {
        self == .neutral
    }

    var targetNeutralTemperature: Double {
        6500 - temperature * 25
    }
}

extension Double {
    nonisolated func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
