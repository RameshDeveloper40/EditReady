import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Timeline audio clip view")
@MainActor
struct TimelineAudioClipViewTests {
    private func makeView(
        duration: Double = 3,
        timelineStart: Double = 0,
        name: String = "Music",
        waveform: [Float]? = nil,
        pixelsPerSecond: Double = 60,
        isSelected: Bool = false,
        canSplitAtPlayhead: Bool = false
    ) -> TimelineAudioClipView {
        TimelineAudioClipView(
            clip: TimelineAudioClip(
                assetID: UUID(),
                sourceRange: TimeRange(start: 0, duration: duration),
                timelineStart: timelineStart
            ),
            name: name,
            waveform: waveform,
            pixelsPerSecond: pixelsPerSecond,
            isSelected: isSelected,
            onSelect: {},
            onTrim: { _, _ in },
            onTrimEnded: {},
            onMove: { _ in },
            onDelete: {},
            onSplit: {},
            canSplitAtPlayhead: canSplitAtPlayhead
        )
    }

    @Test func rendersSelectedAndUnselectedStates() {
        ViewHost.render(makeView(isSelected: false), size: CGSize(width: 400, height: 80))
        ViewHost.render(makeView(isSelected: true), size: CGSize(width: 400, height: 80))
    }

    @Test(arguments: [
        [Float](),
        [0.3],
        [0.1, 0.4, 0.9, 0.6, 0.2],
        Array(repeating: Float(0.5), count: 96)
    ])
    func rendersWaveformVariants(peaks: [Float]) {
        ViewHost.render(makeView(waveform: peaks), size: CGSize(width: 400, height: 80))
    }

    @Test func rendersWithoutWaveform() {
        ViewHost.render(makeView(waveform: nil), size: CGSize(width: 400, height: 80))
    }

    @Test(arguments: [20.0, 60.0, 180.0])
    func rendersAtZoomLevels(pixelsPerSecond: Double) {
        ViewHost.render(
            makeView(duration: 2, pixelsPerSecond: pixelsPerSecond),
            size: CGSize(width: 600, height: 80)
        )
    }

    @Test func rendersMinimumWidthForTinyClip() {
        ViewHost.render(makeView(duration: 0.01), size: CGSize(width: 400, height: 80))
    }

    @Test func rendersSplitAvailabilityStates() {
        ViewHost.render(makeView(canSplitAtPlayhead: true), size: CGSize(width: 400, height: 80))
        ViewHost.render(makeView(canSplitAtPlayhead: false), size: CGSize(width: 400, height: 80))
    }

    @Test func rendersOffsetClipWithLongName() {
        ViewHost.render(
            makeView(
                duration: 5,
                timelineStart: 12,
                name: "A very long audio clip name that should be truncated"
            ),
            size: CGSize(width: 400, height: 80)
        )
    }

    @Test func rendersSelectedClipWithWaveformAndSplitAvailability() {
        ViewHost.render(
            makeView(waveform: [0.3, 0.7, 0.4], isSelected: true, canSplitAtPlayhead: true),
            size: CGSize(width: 400, height: 80)
        )
    }

    @Test func rendersZeroDurationClip() {
        ViewHost.render(makeView(duration: 0), size: CGSize(width: 400, height: 80))
    }

    @Test func rendersLongClipAtHighZoom() {
        ViewHost.render(
            makeView(duration: 90, pixelsPerSecond: 180),
            size: CGSize(width: 600, height: 80)
        )
    }

    @Test func rendersClipStartingFarPastVisibleWidth() {
        ViewHost.render(
            makeView(duration: 4, timelineStart: 400),
            size: CGSize(width: 400, height: 80)
        )
    }
}
