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

    @Test func canSplitMirrorsEdgeGuards() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 2))

        #expect(timeline.canSplit(at: 1))
        #expect(!timeline.canSplit(at: 0.01))
        #expect(!timeline.canSplit(at: 1.99))
        #expect(!timeline.canSplit(at: 5))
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

@Suite("Timeline clip speed and freeze frame")
struct TimelineClipSpeedTests {
    private func makeClip(duration: Double, speed: Double = 1, freezeFrameTime: Double? = nil) -> TimelineClip {
        TimelineClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0, duration: duration),
            speed: speed,
            freezeFrameTime: freezeFrameTime
        )
    }

    @Test func durationScalesBySpeed() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 10, speed: 2))
        #expect(abs(timeline.clips[0].duration - 5) < 0.001)

        timeline.setSpeed(0.5, clipID: timeline.clips[0].id)
        #expect(abs(timeline.clips[0].duration - 20) < 0.001)
    }

    @Test func speedClampsToPositive() {
        let clip = TimelineClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0, duration: 4),
            speed: -2
        )
        #expect(clip.speed > 0)
    }

    @Test func freezeFrameDurationIsSourceRangeDuration() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 4, freezeFrameTime: 2))
        #expect(abs(timeline.clips[0].duration - 4) < 0.001)
        #expect(timeline.clips[0].freezeFrameTime == 2)
    }

    @Test func setSpeedUpdatesDurationAndRipples() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 4))
        timeline.append(makeClip(duration: 2))
        #expect(timeline.duration == 6)

        timeline.setSpeed(2, clipID: timeline.clips[0].id)
        #expect(abs(timeline.clips[0].duration - 2) < 0.001)
        #expect(abs(timeline.duration - 4) < 0.001)
    }

    @Test func setFreezeFrameClampsToSourceRange() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 4))
        timeline.setFreezeFrame(10, clipID: timeline.clips[0].id)
        #expect(timeline.clips[0].freezeFrameTime == 4)
        timeline.setFreezeFrame(-1, clipID: timeline.clips[0].id)
        #expect(timeline.clips[0].freezeFrameTime == 0)
    }

    @Test func splitAtSpeedConvertsTimelineTimeToSourceTime() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 10, speed: 2)) // occupies 5 seconds on timeline
        let didSplit = timeline.split(at: 2) // 2 seconds into the clip on timeline
        #expect(didSplit)
        #expect(timeline.clips.count == 2)
        // 2 timeline seconds at 2x speed = 4 source seconds
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 4))
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 4, duration: 6))
    }

    @Test func trimAtSpeedConvertsDeltaToSourceTime() {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 10, speed: 2))
        timeline.trim(clipID: timeline.clips[0].id, edge: .trailing, by: -2, assetDuration: 10)
        // -2 timeline seconds at 2x speed = -4 source seconds
        #expect(abs(timeline.clips[0].sourceRange.duration - 6) < 0.001)
    }

    @Test func codableRoundTripPreservesSpeedAndFreezeFrame() throws {
        var timeline = Timeline.empty
        timeline.append(makeClip(duration: 4, speed: 1.5, freezeFrameTime: 2))
        let data = try JSONEncoder().encode(timeline)
        let decoded = try JSONDecoder().decode(Timeline.self, from: data)
        #expect(abs(decoded.clips[0].speed - 1.5) < 0.001)
        #expect(decoded.clips[0].freezeFrameTime == 2)
    }
}

@Suite("Timeline audio tracks")
struct TimelineAudioTrackTests {
    private func makeAudioClip(start: Double, duration: Double, sourceStart: Double = 0) -> TimelineAudioClip {
        TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: sourceStart, duration: duration),
            timelineStart: start
        )
    }

    @Test func defaultTimelineHasOneAudioTrack() {
        #expect(Timeline.empty.audioTracks.count == 1)
        #expect(Timeline.empty.audioTracks[0].isEmpty)
    }

    @Test func appendAddsClipAndExtendsDuration() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 2, duration: 3)
        let didAppend = timeline.appendAudioClip(clip, trackIndex: 0)
        #expect(didAppend)
        #expect(timeline.duration == 5)
    }

    @Test func appendRejectsOverlappingClip() {
        var timeline = Timeline.empty
        let didAppendFirst = timeline.appendAudioClip(makeAudioClip(start: 0, duration: 4), trackIndex: 0)
        let didAppendOverlap = timeline.appendAudioClip(makeAudioClip(start: 3, duration: 2), trackIndex: 0)
        #expect(didAppendFirst)
        #expect(!didAppendOverlap)
        #expect(timeline.audioTracks[0].count == 1)
    }

    @Test func appendAllowsAdjacentClips() {
        var timeline = Timeline.empty
        let didAppendFirst = timeline.appendAudioClip(makeAudioClip(start: 0, duration: 2), trackIndex: 0)
        let didAppendSecond = timeline.appendAudioClip(makeAudioClip(start: 2, duration: 2), trackIndex: 0)
        #expect(didAppendFirst)
        #expect(didAppendSecond)
        #expect(timeline.audioTracks[0].count == 2)
    }

    @Test func appendToMissingTrackIsRejected() {
        var timeline = Timeline.empty
        let didAppend = timeline.appendAudioClip(makeAudioClip(start: 0, duration: 1), trackIndex: 5)
        #expect(!didAppend)
    }

    @Test func addAudioTrackReturnsNewIndex() {
        var timeline = Timeline.empty
        let index = timeline.addAudioTrack()
        #expect(index == 1)
        #expect(timeline.audioTracks.count == 2)
    }

    @Test func removeAudioTrackKeepsAtLeastOne() {
        var timeline = Timeline.empty
        timeline.removeAudioTrack(at: 0)
        #expect(timeline.audioTracks.count == 1)
        _ = timeline.addAudioTrack()
        timeline.removeAudioTrack(at: 0)
        #expect(timeline.audioTracks.count == 1)
    }

    @Test func removeAudioTrackDropsItsClips() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()
        _ = timeline.appendAudioClip(makeAudioClip(start: 0, duration: 1), trackIndex: 1)
        timeline.removeAudioTrack(at: 1)
        #expect(timeline.allAudioClips.isEmpty)
    }

    @Test func deleteAudioClipRemovesIt() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 1)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        timeline.deleteAudioClip(id: clip.id)
        #expect(timeline.allAudioClips.isEmpty)
        #expect(timeline.duration == 0)
    }

    @Test func moveAudioClipRepositions() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        let didMove = timeline.moveAudioClip(id: clip.id, toTimelineStart: 5)
        #expect(didMove)
        #expect(timeline.audioClip(id: clip.id)?.timelineStart == 5)
    }

    @Test func moveAudioClipRejectsOverlap() {
        var timeline = Timeline.empty
        let first = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(first, trackIndex: 0)
        _ = timeline.appendAudioClip(makeAudioClip(start: 4, duration: 2), trackIndex: 0)
        let didMove = timeline.moveAudioClip(id: first.id, toTimelineStart: 3)
        #expect(!didMove)
        #expect(timeline.audioClip(id: first.id)?.timelineStart == 0)
    }

    @Test func moveAudioClipClampsToZero() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 2, duration: 1)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        let didMove = timeline.moveAudioClip(id: clip.id, toTimelineStart: -5)
        #expect(didMove)
        #expect(timeline.audioClip(id: clip.id)?.timelineStart == 0)
    }

    @Test func trimAudioLeadingKeepsRemainingAudioInPlace() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 2, duration: 4)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        timeline.trimAudioClip(id: clip.id, edge: .leading, by: 1, assetDuration: 10)
        let trimmed = timeline.audioClip(id: clip.id)
        #expect(trimmed?.sourceRange == TimeRange(start: 1, duration: 3))
        #expect(trimmed?.timelineStart == 3)
    }

    @Test func trimAudioTrailingClampsToAssetDuration() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        timeline.trimAudioClip(id: clip.id, edge: .trailing, by: 50, assetDuration: 3)
        #expect(timeline.audioClip(id: clip.id)?.sourceRange == TimeRange(start: 0, duration: 3))
    }

    @Test func trimAudioRejectsOverlap() {
        var timeline = Timeline.empty
        let first = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(first, trackIndex: 0)
        _ = timeline.appendAudioClip(makeAudioClip(start: 2.5, duration: 2), trackIndex: 0)
        timeline.trimAudioClip(id: first.id, edge: .trailing, by: 1, assetDuration: 10)
        #expect(timeline.audioClip(id: first.id)?.sourceRange.duration == 2)
    }

    @Test func splitAudioClipProducesTwo() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 1, duration: 4)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        let didSplit = timeline.splitAudioClip(id: clip.id, at: 3)
        #expect(didSplit)
        #expect(timeline.audioTracks[0].count == 2)
        #expect(timeline.audioTracks[0][0].sourceRange == TimeRange(start: 0, duration: 2))
        #expect(timeline.audioTracks[0][1].sourceRange == TimeRange(start: 2, duration: 2))
        #expect(timeline.audioTracks[0][1].timelineStart == 3)
    }

    @Test func canSplitAudioClipMirrorsEdgeGuards() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)

        #expect(timeline.canSplitAudioClip(id: clip.id, at: 1))
        #expect(!timeline.canSplitAudioClip(id: clip.id, at: 0.01))
        #expect(!timeline.canSplitAudioClip(id: clip.id, at: 1.99))
        #expect(!timeline.canSplitAudioClip(id: UUID(), at: 1))
    }

    @Test func splitAudioTooCloseToEdgeIsRejected() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)
        let didSplitAtStart = timeline.splitAudioClip(id: clip.id, at: 0.01)
        let didSplitAtEnd = timeline.splitAudioClip(id: clip.id, at: 1.99)
        #expect(!didSplitAtStart)
        #expect(!didSplitAtEnd)
        #expect(timeline.audioTracks[0].count == 1)
    }

    @Test func durationUsesLongestTrack() {
        var timeline = Timeline.empty
        _ = timeline.appendAudioClip(makeAudioClip(start: 10, duration: 5), trackIndex: 0)
        #expect(timeline.duration == 15)
    }

    @Test func emptyOnlyWhenAllTracksEmpty() {
        var timeline = Timeline.empty
        _ = timeline.appendAudioClip(makeAudioClip(start: 0, duration: 1), trackIndex: 0)
        #expect(!timeline.isEmpty)
        timeline.deleteAudioClip(id: timeline.audioTracks[0][0].id)
        #expect(timeline.isEmpty)
    }

    @Test func audioTrackSettingsDefaultsToEnabledUnmuted() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()
        _ = timeline.addAudioTrack()

        #expect(timeline.audioTrackSettings(at: 0) == AudioTrackSettings(isEnabled: true, isMuted: false))
        #expect(timeline.audioTrackSettings(at: 1).isEnabled == true)
        #expect(timeline.audioTrackSettings(at: 1).isMuted == false)
    }

    @Test func setAudioTrackEnabledFlipsState() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()

        let didDisable = timeline.setAudioTrackEnabled(false, trackIndex: 0)
        #expect(didDisable)
        #expect(timeline.audioTrackSettings(at: 0).isEnabled == false)

        let didEnable = timeline.setAudioTrackEnabled(true, trackIndex: 0)
        #expect(didEnable)
        #expect(timeline.audioTrackSettings(at: 0).isEnabled == true)
    }

    @Test func setAudioTrackMutedFlipsStateIndependently() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()

        let didMute = timeline.setAudioTrackMuted(true, trackIndex: 0)
        #expect(didMute)
        #expect(timeline.audioTrackSettings(at: 0).isMuted == true)
        #expect(timeline.audioTrackSettings(at: 0).isEnabled == true)

        let didUnmute = timeline.setAudioTrackMuted(false, trackIndex: 0)
        #expect(didUnmute)
        #expect(timeline.audioTrackSettings(at: 0).isMuted == false)
    }

    @Test func outOfBoundsTrackIndexReturnsFalse() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()

        let didDisable = timeline.setAudioTrackEnabled(false, trackIndex: 5)
        #expect(!didDisable)
        let didMute = timeline.setAudioTrackMuted(true, trackIndex: 5)
        #expect(!didMute)
        #expect(timeline.audioTrackSettings[5] == nil)
    }

    @Test func removeAudioTrackReindexesSettings() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()
        _ = timeline.addAudioTrack()
        _ = timeline.addAudioTrack()

        timeline.setAudioTrackEnabled(false, trackIndex: 0)
        timeline.setAudioTrackMuted(true, trackIndex: 2)

        timeline.removeAudioTrack(at: 1)

        #expect(timeline.audioTracks.count == 2)
        #expect(timeline.audioTrackSettings(at: 0).isEnabled == false)
        #expect(timeline.audioTrackSettings(at: 1).isMuted == true)
    }

    @Test func trimmedCarriesOverTrackSettings() {
        var timeline = Timeline.empty
        _ = timeline.addAudioTrack()
        _ = timeline.addAudioTrack()

        timeline.setAudioTrackMuted(true, trackIndex: 1)

        let trimmed = timeline.trimmed(to: TimeRange(start: 0, duration: 1))
        #expect(trimmed.audioTrackSettings(at: 0).isMuted == false)
        #expect(trimmed.audioTrackSettings(at: 1).isMuted == true)
    }

    @Test func audioTrackSettingsIsCodable() throws {
        var timeline = Timeline.empty
        let index = timeline.addAudioTrack()
        timeline.setAudioTrackEnabled(false, trackIndex: index)
        timeline.setAudioTrackMuted(true, trackIndex: index)

        let encoded = try JSONEncoder().encode(timeline)
        let decoded = try JSONDecoder().decode(Timeline.self, from: encoded)

        #expect(decoded.audioTrackSettings(at: index) == AudioTrackSettings(isEnabled: false, isMuted: true))
    }

    // MARK: - Overlay (V2) clip tests

    private func makeOverlayClip(duration: Double, start: Double = 0) -> TimelineOverlayClip {
        TimelineOverlayClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: start, duration: duration),
            timelineStart: start
        )
    }

    @Test func appendOverlayClipAddsToOverlayLane() {
        var timeline = Timeline.empty
        let first = makeOverlayClip(duration: 3)
        let second = makeOverlayClip(duration: 2, start: 4)
        let didAppendFirst = timeline.appendOverlayClip(first)
        let didAppendSecond = timeline.appendOverlayClip(second)
        #expect(didAppendFirst)
        #expect(didAppendSecond)
        #expect(timeline.overlayClips.count == 2)
        #expect(timeline.overlayClips.map(\.timelineStart) == [0, 4])
    }

    @Test func appendOverlayClipRejectsOverlap() {
        var timeline = Timeline.empty
        let first = makeOverlayClip(duration: 3)
        let overlapping = makeOverlayClip(duration: 2, start: 1)
        let didAppendFirst = timeline.appendOverlayClip(first)
        let didAppendOverlap = timeline.appendOverlayClip(overlapping)
        #expect(didAppendFirst)
        #expect(!didAppendOverlap)
        #expect(timeline.overlayClips.count == 1)
    }

    @Test func deleteOverlayClipRemovesOnlyMatching() {
        var timeline = Timeline.empty
        let first = makeOverlayClip(duration: 1)
        let second = makeOverlayClip(duration: 2, start: 2)
        timeline.appendOverlayClip(first)
        timeline.appendOverlayClip(second)
        timeline.deleteOverlayClip(id: first.id)
        #expect(timeline.overlayClips.map(\.id) == [second.id])
    }

    @Test func moveOverlayClipUpdatesStartAndSorts() {
        var timeline = Timeline.empty
        let first = makeOverlayClip(duration: 1, start: 0)
        let second = makeOverlayClip(duration: 1, start: 5)
        timeline.appendOverlayClip(first)
        timeline.appendOverlayClip(second)
        let didMove = timeline.moveOverlayClip(id: first.id, toTimelineStart: 6)
        #expect(didMove)
        #expect(timeline.overlayClips.map(\.timelineStart) == [5, 6])
    }

    @Test func moveOverlayClipRejectsOverlap() {
        var timeline = Timeline.empty
        let first = makeOverlayClip(duration: 3, start: 0)
        let second = makeOverlayClip(duration: 2, start: 4)
        timeline.appendOverlayClip(first)
        timeline.appendOverlayClip(second)
        let didMove = timeline.moveOverlayClip(id: second.id, toTimelineStart: 1)
        #expect(!didMove)
        #expect(timeline.overlayClips.map(\.timelineStart) == [0, 4])
    }

    @Test func trimOverlayClipLeadingShiftsTimelineStart() {
        var timeline = Timeline.empty
        let clip = makeOverlayClip(duration: 4, start: 2)
        timeline.appendOverlayClip(clip)
        timeline.trimOverlayClip(id: clip.id, edge: .leading, by: 1, assetDuration: 10)
        #expect(timeline.overlayClip(id: clip.id)?.sourceRange == TimeRange(start: 3, duration: 3))
        #expect(timeline.overlayClip(id: clip.id)?.timelineStart == 3)
    }

    @Test func splitOverlayClipProducesTwoClips() {
        var timeline = Timeline.empty
        let clip = makeOverlayClip(duration: 4, start: 2)
        timeline.appendOverlayClip(clip)
        let didSplit = timeline.splitOverlayClip(id: clip.id, at: 4)
        #expect(didSplit)
        #expect(timeline.overlayClips.count == 2)
        #expect(timeline.overlayClips[0].sourceRange == TimeRange(start: 2, duration: 2))
        #expect(timeline.overlayClips[1].sourceRange == TimeRange(start: 4, duration: 2))
        #expect(timeline.overlayClips[1].timelineStart == 4)
    }

    @Test func durationIncludesOverlayClips() {
        var timeline = Timeline.empty
        _ = timeline.appendOverlayClip(makeOverlayClip(duration: 5, start: 10))
        #expect(timeline.duration == 15)
    }

    @Test func isEmptyIncludesOverlayClips() {
        var timeline = Timeline.empty
        #expect(timeline.isEmpty)
        _ = timeline.appendOverlayClip(makeOverlayClip(duration: 1))
        #expect(!timeline.isEmpty)
        timeline.deleteOverlayClip(id: timeline.overlayClips[0].id)
        #expect(timeline.isEmpty)
    }

    @Test func codableRoundTripPreservesOverlays() throws {
        var timeline = Timeline.empty
        let clip = makeOverlayClip(duration: 2, start: 1)
        timeline.appendOverlayClip(clip)
        let data = try JSONEncoder().encode(timeline)
        let decoded = try JSONDecoder().decode(Timeline.self, from: data)
        #expect(decoded.overlayClips.count == 1)
        #expect(decoded.overlayClips[0].timelineStart == 1)
        #expect(decoded.overlayClips[0].sourceRange == TimeRange(start: 1, duration: 2))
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
