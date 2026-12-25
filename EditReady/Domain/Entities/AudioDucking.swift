import Foundation

/// Per-clip ducking settings. When enabled, the clip plays at full volume
/// except under speech, where it drops to `duckedVolume`.
nonisolated struct AudioDuckingSettings: Equatable, Codable, Sendable {
    var isEnabled: Bool
    var duckedVolume: Double
    var fadeSeconds: Double

    init(isEnabled: Bool = true, duckedVolume: Double = 0.25, fadeSeconds: Double = 0.25) {
        self.isEnabled = isEnabled
        self.duckedVolume = min(max(duckedVolume, 0), 1)
        self.fadeSeconds = min(max(fadeSeconds, 0), 2)
    }

    static let `default` = AudioDuckingSettings()
}

/// One constant-volume plateau of a ducked clip on the timeline.
nonisolated struct DuckingSegment: Equatable, Sendable {
    let start: Double
    let duration: Double
    let volume: Double

    init(start: Double, duration: Double, volume: Double) {
        self.start = max(0, start)
        self.duration = max(0, duration)
        self.volume = min(max(volume, 0), 1)
    }

    var end: Double { start + duration }
}
