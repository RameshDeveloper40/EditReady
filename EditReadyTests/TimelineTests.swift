import Foundation
import Testing
@testable import EditReady

@Suite("Timeline")
struct TimelineTests {
    private func makeClip(duration: Double, start: Double = 0) -> TimelineClip {
        TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: start, duration: duration))
    }

    @Test func appendAddsClipAndDuration() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 3))
        timeline.append(makeClip(duration: 2))
        #expect(timeline.clips.count == 2)
        #expect(timeline.duration == 5)
    }

    @Test func deleteRemovesOnlyMatchingClip() {
        var timeline = Timeline.empty
        let first = makeClip(duration: 1)
        let second = makeClip(duration: 2)
        timeline.append(first)
        timeline.append(second)
        timeline.delete(clipID: first.id)
        #expect(timeline.clips.map(\.id) == [second.id])
    }

    @Test func moveSwapsNeighbourClips() {
        var timeline = Timeline.empty
        let first = makeClip(duration: 1)
        let second = makeClip(duration: 2)
        timeline.append(first)
        timeline.append(second)
        timeline.move(clipID: second.id, offset: -1)
        #expect(timeline.clips.map(\.id) == [second.id, first.id])
    }

    @Test func moveOutOfBoundsIsIgnored() {
        var timeline = Timeline.empty
        let only = makeClip(duration: 1)
        timeline.append(only)
        timeline.move(clipID: only.id, offset: -1)
        #expect(timeline.clips.map(\.id) == [only.id])
    }

    @Test func splitAtMiddleProducesTwoSourceRanges() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 10, start: 2))
        let didSplit = timeline.split(at: 4)
        #expect(didSplit)
        #expect(timeline.clips.count == 2)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 2, duration: 4))
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 6, duration: 6))
    }

    @Test func splitOutsideClipReturnsFalse() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 2))
        let didSplit = timeline.split(at: 5)
        #expect(!didSplit)
        #expect(timeline.clips.count == 1)
    }

    @Test func splitTooCloseToEdgeReturnsFalse() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 2))
        let didSplitAtStart = timeline.split(at: 0.01)
        let didSplitAtEnd = timeline.split(at: 1.99)
        #expect(!didSplitAtStart)
        #expect(!didSplitAtEnd)
    }

    @Test func splitAcrossSecondClipUsesTimelineTime() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 2))
        timeline.append(makeClip(duration: 4, start: 10))
        let didSplit = timeline.split(at: 3)
        #expect(didSplit)
        #expect(timeline.clips.count == 3)
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 10, duration: 1))
        #expect(timeline.clips[2].sourceRange == TimeRange(start: 11, duration: 3))
    }

    @Test func trimLeadingKeepsMinimumDuration() {
        var timeline = Timeline.empty
        let clip = makeClip(duration: 2)
        timeline.append(clip)
        timeline.trim(clipID: clip.id, edge: .leading, by: 5, assetDuration: 2)
        #expect(abs(timeline.clips[0].sourceRange.duration - 0.05) < 0.001)
    }

    @Test func trimLeadingCannotGoBelowZero() {
        var timeline = Timeline.empty
        let clip = makeClip(duration: 2, start: 1)
        timeline.append(clip)
        timeline.trim(clipID: clip.id, edge: .leading, by: -5, assetDuration: 5)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 3))
    }

    @Test func trimTrailingClampsToAssetDuration() {
        var timeline = Timeline.empty
        let clip = makeClip(duration: 2)
        timeline.append(clip)
        timeline.trim(clipID: clip.id, edge: .trailing, by: 50, assetDuration: 3)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 3))
    }

    @Test func timeRangeClampsNegatives() {
        let range = TimeRange(start: -5, duration: -1)
        #expect(range == TimeRange(start: 0, duration: 0))
    }

    @Test func timeRangeContainsHalfOpenInterval() {
        let range = TimeRange(start: 1, duration: 2)
        #expect(range.contains(2))
        #expect(!range.contains(3))
    }
}

@Suite("Timeline history")
struct TimelineHistoryTests {
    private func makeTimeline() -> Timeline {
        Timeline(clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))])
    }

    @Test func undoRestoresPreviousAndRedoReturns() {
        var history = TimelineHistory()
        let oneClipTimeline = makeTimeline()
        history.record(.empty)
        #expect(history.undo(current: oneClipTimeline) == .empty)
        #expect(history.redo(current: .empty) == oneClipTimeline)
    }

    @Test func undoWithoutHistoryReturnsNil() {
        var history = TimelineHistory()
        #expect(history.undo(current: .empty) == nil)
        #expect(history.redo(current: .empty) == nil)
    }

    @Test func recordingClearsRedoStack() {
        var history = TimelineHistory()
        let oneClipTimeline = makeTimeline()
        history.record(.empty)
        _ = history.undo(current: oneClipTimeline)
        history.record(oneClipTimeline)
        #expect(!history.canRedo)
    }

    @Test func historyIsCappedAtFiftyEntries() {
        var history = TimelineHistory()
        for _ in 0..<60 {
            history.record(.empty)
        }
        var current = Timeline.empty
        var undoCount = 0
        while let previous = history.undo(current: current) {
            current = previous
            undoCount += 1
        }
        #expect(undoCount == 50)
    }
}
