import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Timeline clip view")
@MainActor
struct TimelineClipViewTests {
    private func makeView(
        duration: Double = 3,
        name: String = "Take 1",
        waveform: [Float]? = nil,
        pixelsPerSecond: Double = 60,
        isSelected: Bool = false,
        canMoveLeft: Bool = true,
        canMoveRight: Bool = true
    ) -> TimelineClipView {
        TimelineClipView(
            clip: TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: duration)),
            name: name,
            waveform: waveform,
            pixelsPerSecond: pixelsPerSecond,
            isSelected: isSelected,
            onSelect: { _ in },
            onTrim: { _, _ in },
            onTrimEnded: {},
            onDelete: {},
            onMove: { _ in },
            canMoveLeft: canMoveLeft,
            canMoveRight: canMoveRight
        )
    }

    @Test func rendersSelectedAndUnselectedStates() {
        ViewHost.render(makeView(isSelected: false), size: CGSize(width: 400, height: 100))
        ViewHost.render(makeView(isSelected: true), size: CGSize(width: 400, height: 100))
    }

    @Test(arguments: [
        [Float](),
        [0.5],
        [0.1, 0.4, 0.9, 0.6, 0.2],
        Array(repeating: Float(0.7), count: 64)
    ])
    func rendersWaveformVariants(peaks: [Float]) {
        ViewHost.render(makeView(waveform: peaks), size: CGSize(width: 400, height: 100))
    }

    @Test func rendersWithoutWaveform() {
        ViewHost.render(makeView(waveform: nil), size: CGSize(width: 400, height: 100))
    }

    @Test(arguments: [20.0, 60.0, 180.0, 600.0])
    func rendersAtZoomLevels(pixelsPerSecond: Double) {
        ViewHost.render(
            makeView(duration: 2, pixelsPerSecond: pixelsPerSecond),
            size: CGSize(width: 700, height: 100)
        )
    }

    @Test func rendersTinyAndLongClips() {
        ViewHost.render(makeView(duration: 0.05), size: CGSize(width: 400, height: 100))
        ViewHost.render(
            makeView(
                duration: 40,
                name: "A very long take name that should be truncated by the line limit"
            ),
            size: CGSize(width: 400, height: 100)
        )
    }

    @Test func rendersWhenClipCannotMoveEitherWay() {
        ViewHost.render(
            makeView(canMoveLeft: false, canMoveRight: false),
            size: CGSize(width: 400, height: 100)
        )
    }

    @Test func rendersSelectedClipWithWaveform() {
        ViewHost.render(
            makeView(waveform: [0.2, 0.8, 0.5], isSelected: true),
            size: CGSize(width: 400, height: 100)
        )
    }

    @Test func rendersOneWayMoveAvailability() {
        ViewHost.render(makeView(canMoveLeft: false), size: CGSize(width: 400, height: 100))
        ViewHost.render(makeView(canMoveRight: false), size: CGSize(width: 400, height: 100))
    }

    @Test func rendersZeroDurationClip() {
        ViewHost.render(makeView(duration: 0), size: CGSize(width: 400, height: 100))
    }

    @Test func rendersLongClipAtHighZoom() {
        ViewHost.render(
            makeView(duration: 120, pixelsPerSecond: 600),
            size: CGSize(width: 700, height: 100)
        )
    }
}
