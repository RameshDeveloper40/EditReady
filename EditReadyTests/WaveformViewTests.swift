import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Waveform view")
@MainActor
struct WaveformViewTests {
    @Test func rendersEmptyPeaks() {
        ViewHost.render(WaveformView(peaks: []), size: CGSize(width: 300, height: 60))
    }

    @Test func rendersSinglePeak() {
        ViewHost.render(WaveformView(peaks: [0.5]), size: CGSize(width: 300, height: 60))
    }

    @Test func rendersFullScalePeaks() {
        let peaks = (0..<120).map { index in Float(index % 10) / 10 }
        ViewHost.render(WaveformView(peaks: peaks), size: CGSize(width: 600, height: 120))
    }

    @Test func clampsOutOfRangePeaks() {
        ViewHost.render(WaveformView(peaks: [-2, 0.5, 7]), size: CGSize(width: 300, height: 60))
    }

    @Test func rendersWithCustomColor() {
        ViewHost.render(
            WaveformView(peaks: [0.2, 0.8, 0.4], color: .red),
            size: CGSize(width: 300, height: 60)
        )
    }

    @Test func rendersInZeroSizedFrame() {
        ViewHost.render(WaveformView(peaks: [0.5, 0.9]), size: .zero)
    }

    @Test(arguments: [1.0, 7.5, 400.0])
    func rendersAtDifferentWidths(width: Double) {
        ViewHost.render(
            WaveformView(peaks: [0.1, 0.9, 0.3, 0.7]),
            size: CGSize(width: width, height: 40)
        )
    }
}
