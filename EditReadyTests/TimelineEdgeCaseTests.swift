import Foundation
import Testing
@testable import EditReady

@Suite("Timeline edge cases")
struct TimelineEdgeCaseTests {
    private func makeClip(duration: Double, start: Double = 0) -> TimelineClip {
        TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: start, duration: duration))
    }

    private func makeAudioClip(start: Double, duration: Double, sourceStart: Double = 0) -> TimelineAudioClip {
        TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: sourceStart, duration: duration),
            timelineStart: start
        )
    }

    @Test func trimmedWithoutARangeReturnsSelf() {
        let timeline = Timeline(clips: [makeClip(duration: 5)])

        #expect(timeline.trimmed(to: nil) == timeline)
        #expect(timeline.trimmed(to: TimeRange(start: 0, duration: 0)) == timeline)
    }

    @Test func trimmedAdjustsVideoSourceRanges() {
        let clip = makeClip(duration: 10, start: 2)
        let timeline = Timeline(clips: [clip])

        let trimmed = timeline.trimmed(to: TimeRange(start: 3, duration: 5))

        #expect(trimmed.clips.count == 1)
        #expect(trimmed.clips[0].id == clip.id)
        #expect(trimmed.clips[0].sourceRange == TimeRange(start: 5, duration: 5))
    }

    @Test func trimmedShiftsAudioClipsToTheRangeStart() {
        let timeline = Timeline(audioTracks: [[makeAudioClip(start: 2, duration: 4, sourceStart: 1)]])

        let trimmed = timeline.trimmed(to: TimeRange(start: 3, duration: 2))

        #expect(trimmed.audioTracks[0].count == 1)
        #expect(trimmed.audioTracks[0][0].timelineStart == 0)
        #expect(trimmed.audioTracks[0][0].sourceRange == TimeRange(start: 2, duration: 2))
    }

    @Test func trimmedClampsTitlesToTheRange() {
        let timeline = Timeline(
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 5, duration: 4)]
        )

        let trimmed = timeline.trimmed(to: TimeRange(start: 6, duration: 2))

        #expect(trimmed.titles.count == 1)
        #expect(trimmed.titles[0].timelineStart == 0)
        #expect(trimmed.titles[0].duration == 2)
    }

    @Test func trimmedDropsEverythingOutsideTheRange() {
        let timeline = Timeline(
            clips: [makeClip(duration: 2)],
            audioTracks: [[makeAudioClip(start: 0, duration: 2)]],
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 2)]
        )

        let trimmed = timeline.trimmed(to: TimeRange(start: 5, duration: 2))

        #expect(trimmed.clips.isEmpty)
        #expect(trimmed.allAudioClips.isEmpty)
        #expect(trimmed.titles.isEmpty)
    }

    @Test func indexOfUnknownClipIsNil() {
        #expect(Timeline.empty.index(of: UUID()) == nil)
    }

    @Test func timelineRangeSumsPrecedingClipDurations() {
        let timeline = Timeline(clips: [makeClip(duration: 2), makeClip(duration: 3)])

        #expect(timeline.timelineRange(ofClipAt: 0) == TimeRange(start: 0, duration: 2))
        #expect(timeline.timelineRange(ofClipAt: 1) == TimeRange(start: 2, duration: 3))
    }

    @Test func insertAtMiddleSplitsAndPlacesTheClip() {
        var timeline = Timeline(clips: [makeClip(duration: 10)])
        let inserted = makeClip(duration: 1)

        timeline.insert(inserted, at: 4)

        #expect(timeline.clips.count == 3)
        #expect(timeline.clips.map(\.duration) == [4, 1, 6])
        #expect(timeline.clips[1].id == inserted.id)
    }

    @Test func insertClampsToTheTimelineBounds() {
        var timeline = Timeline.empty
        let clip = makeClip(duration: 2)

        timeline.insert(clip, at: 50)

        #expect(timeline.clips.map(\.id) == [clip.id])
    }

    @Test func splitBySourceTimeProducesTwoRanges() {
        var timeline = Timeline(clips: [makeClip(duration: 10, start: 2)])

        let didSplit = timeline.split(clipID: timeline.clips[0].id, atSourceTime: 6)

        #expect(didSplit)
        #expect(timeline.clips.map(\.sourceRange) == [
            TimeRange(start: 2, duration: 4),
            TimeRange(start: 6, duration: 6)
        ])
    }

    @Test func splitBySourceTimeRejectsUnknownClipsAndEdges() {
        var timeline = Timeline(clips: [makeClip(duration: 10, start: 2)])
        let clipID = timeline.clips[0].id

        let didSplitUnknownClip = timeline.split(clipID: UUID(), atSourceTime: 6)
        #expect(!didSplitUnknownClip)
        let didSplitBeforeStart = timeline.split(clipID: clipID, atSourceTime: 2.01)
        #expect(!didSplitBeforeStart)
        let didSplitPastEnd = timeline.split(clipID: clipID, atSourceTime: 11.99)
        #expect(!didSplitPastEnd)
        #expect(timeline.clips.count == 1)
    }

    @Test func cutSourceSplitsTheMiddleAndLeavesOtherAssets() {
        let target = makeClip(duration: 10)
        let other = makeClip(duration: 5)
        var timeline = Timeline(clips: [target, other])

        timeline.cutSource(assetID: target.assetID, range: TimeRange(start: 3, duration: 3))

        #expect(timeline.clips.count == 3)
        #expect(timeline.clips[0].id == target.id)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 3))
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 6, duration: 4))
        #expect(timeline.clips[2].id == other.id)
    }

    @Test func cutSourceTrimsFromEitherEnd() {
        let target = makeClip(duration: 10)
        var timeline = Timeline(clips: [target])

        timeline.cutSource(assetID: target.assetID, range: TimeRange(start: 0, duration: 4))
        #expect(timeline.clips.map(\.sourceRange) == [TimeRange(start: 4, duration: 6)])

        timeline.cutSource(assetID: target.assetID, range: TimeRange(start: 8, duration: 5))
        #expect(timeline.clips.map(\.sourceRange) == [TimeRange(start: 4, duration: 4)])
    }

    @Test func cutSourceWithZeroDurationDoesNothing() {
        let target = makeClip(duration: 10)
        var timeline = Timeline(clips: [target])

        timeline.cutSource(assetID: target.assetID, range: TimeRange(start: 3, duration: 0))

        #expect(timeline.clips == [target])
    }

    @Test func titleHelpersFindUpdateAndDelete() {
        var timeline = Timeline.empty
        let early = MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 4)
        let late = MotionGraphicsTemplate(style: .lowerThird, timelineStart: 2, duration: 4)
        timeline.appendTitle(late)
        timeline.appendTitle(early)

        #expect(timeline.titles.map(\.id) == [early.id, late.id])
        #expect(timeline.title(id: nil) == nil)
        #expect(timeline.title(id: UUID()) == nil)
        #expect(timeline.activeTitle(at: 3)?.id == late.id)

        var updated = early
        updated.headline = "Updated"
        timeline.updateTitle(updated)
        #expect(timeline.titles.first?.headline == "Updated")

        let unknown = MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 1)
        timeline.updateTitle(unknown)
        #expect(timeline.titles.count == 2)

        timeline.deleteTitle(id: early.id)
        #expect(timeline.titles.map(\.id) == [late.id])
    }

    @Test func audioLookupsReturnNilForUnknownIDs() {
        var timeline = Timeline.empty
        let clip = makeAudioClip(start: 0, duration: 2)
        _ = timeline.appendAudioClip(clip, trackIndex: 0)

        #expect(timeline.audioTrackIndex(of: UUID()) == nil)
        #expect(timeline.audioTrackIndex(of: clip.id) == 0)
        #expect(timeline.audioClip(id: UUID()) == nil)
        #expect(!timeline.overlapsAudioClip(clip, trackIndex: 5))
        #expect(!timeline.overlapsAudioClip(clip, trackIndex: 0))
    }

    @Test func trimmingAnUnknownAudioClipDoesNothing() {
        var timeline = Timeline.empty

        timeline.trimAudioClip(id: UUID(), edge: .trailing, by: 1, assetDuration: 10)

        #expect(timeline.audioTracks == [[]])
    }

    @Test func timelineDecodesMissingKeysAsEmpty() throws {
        let decoded = try JSONDecoder().decode(Timeline.self, from: Data("{}".utf8))

        #expect(decoded.clips.isEmpty)
        #expect(decoded.audioTracks == [[]])
        #expect(decoded.titles.isEmpty)
    }

    @Test func clipDecodesWithoutColorCorrectionAsNeutral() throws {
        let json = """
        {"id":"\(UUID().uuidString)","assetID":"\(UUID().uuidString)","sourceRange":{"start":1,"duration":2}}
        """

        let decoded = try JSONDecoder().decode(TimelineClip.self, from: Data(json.utf8))

        #expect(decoded.colorCorrection == .neutral)
        #expect(decoded.sourceRange == TimeRange(start: 1, duration: 2))
    }

    @Test func durationIncludesTitlesAndIsEmptyIgnoresThem() {
        let timeline = Timeline(
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 10, duration: 2)]
        )

        #expect(timeline.duration == 12)
        #expect(timeline.isEmpty)
    }

    @Test func movingAnUnknownClipIsIgnored() {
        var timeline = Timeline(clips: [makeClip(duration: 1)])

        timeline.move(clipID: UUID(), offset: 1)

        #expect(timeline.clips.count == 1)
    }
}
