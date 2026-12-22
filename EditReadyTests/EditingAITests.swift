import CoreMedia
import Foundation
import Speech
import Testing
@testable import EditReady

@Suite("Source cutting")
struct SourceCuttingTests {
    private func makeClip(assetID: UUID, start: Double, duration: Double) -> TimelineClip {
        TimelineClip(assetID: assetID, sourceRange: TimeRange(start: start, duration: duration))
    }

    @Test func cutInMiddleSplitsClipIntoTwo() {
        let assetID = UUID()
        var timeline = Timeline(clips: [makeClip(assetID: assetID, start: 0, duration: 10)])
        timeline.cutSource(assetID: assetID, range: TimeRange(start: 3, duration: 2))
        #expect(timeline.clips.count == 2)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 3))
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 5, duration: 5))
        #expect(timeline.duration == 8)
    }

    @Test func cutAtLeadingEdgeShortensClip() {
        let assetID = UUID()
        var timeline = Timeline(clips: [makeClip(assetID: assetID, start: 2, duration: 5)])
        timeline.cutSource(assetID: assetID, range: TimeRange(start: 2, duration: 1))
        #expect(timeline.clips.count == 1)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 3, duration: 4))
    }

    @Test func cutAtTrailingEdgeShortensClip() {
        let assetID = UUID()
        var timeline = Timeline(clips: [makeClip(assetID: assetID, start: 2, duration: 5)])
        timeline.cutSource(assetID: assetID, range: TimeRange(start: 6, duration: 2))
        #expect(timeline.clips.count == 1)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 2, duration: 4))
    }

    @Test func cutCoveringWholeClipRemovesIt() {
        let assetID = UUID()
        var timeline = Timeline(clips: [makeClip(assetID: assetID, start: 2, duration: 5)])
        timeline.cutSource(assetID: assetID, range: TimeRange(start: 0, duration: 20))
        #expect(timeline.isEmpty)
    }

    @Test func cutAppliesToEveryClipOfThatAsset() {
        let assetID = UUID()
        var timeline = Timeline(
            clips: [
                makeClip(assetID: assetID, start: 0, duration: 4),
                makeClip(assetID: assetID, start: 0, duration: 4)
            ]
        )
        timeline.cutSource(assetID: assetID, range: TimeRange(start: 1, duration: 1))
        #expect(timeline.clips.count == 4)
        #expect(timeline.duration == 6)
    }

    @Test func cutIgnoresOtherAssets() {
        let assetID = UUID()
        var timeline = Timeline(clips: [makeClip(assetID: assetID, start: 0, duration: 4)])
        timeline.cutSource(assetID: UUID(), range: TimeRange(start: 1, duration: 1))
        #expect(timeline.duration == 4)
    }
}

@Suite("Caption generation")
struct CaptionGenerationTests {
    @Test func wordsMapToTimelineAfterTrim() {
        let assetID = UUID()
        let timeline = Timeline(clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 2, duration: 8))])
        let transcripts = [
            assetID: [TranscriptWord(text: "hello", sourceRange: TimeRange(start: 4, duration: 1))]
        ]
        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
        #expect(cues.count == 1)
        #expect(cues[0].range == TimeRange(start: 2, duration: 1))
    }

    @Test func wordsOutsideClipAreDropped() {
        let assetID = UUID()
        let timeline = Timeline(clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 5, duration: 2))])
        let transcripts = [
            assetID: [TranscriptWord(text: "gone", sourceRange: TimeRange(start: 1, duration: 1))]
        ]
        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
        #expect(cues.isEmpty)
    }

    @Test func cuesBreakOnLongGaps() {
        let assetID = UUID()
        let timeline = Timeline(clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 10))])
        let transcripts = [
            assetID: [
                TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 0.5)),
                TranscriptWord(text: "two", sourceRange: TimeRange(start: 5, duration: 0.5))
            ]
        ]
        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
        #expect(cues.count == 2)
    }

    @Test func cuesJoinNearbyWords() {
        let assetID = UUID()
        let timeline = Timeline(clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 10))])
        let transcripts = [
            assetID: [
                TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 0.5)),
                TranscriptWord(text: "two", sourceRange: TimeRange(start: 0.7, duration: 0.5))
            ]
        ]
        let cues = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
        #expect(cues.count == 1)
        #expect(cues[0].text == "one two")
    }

    @Test func srtFormatsTimestampAndIndex() {
        let cues = [
            CaptionCue(text: "one", range: TimeRange(start: 1.5, duration: 1)),
            CaptionCue(text: "two", range: TimeRange(start: 3, duration: 2))
        ]
        let srt = FormatSRTUseCase().execute(cues)
        #expect(srt.contains("1\n00:00:01,500 --> 00:00:02,500\none"))
        #expect(srt.contains("2\n00:00:03,000 --> 00:00:05,000\ntwo"))
    }
}

@Suite("Filler detection")
struct FillerDetectionTests {
    @Test func detectsFillersCaseAndPunctuationInsensitive() {
        let words = [
            TranscriptWord(text: "Um,", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "LIKE", sourceRange: TimeRange(start: 2, duration: 1))
        ]
        let fillers = DetectFillerWordsUseCase().execute(words: words)
        #expect(fillers.map(\.text) == ["Um,", "LIKE"])
    }

    @Test func detectsHesitationSounds() {
        let words = [
            TranscriptWord(text: "hmm", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "so", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "Mhm.", sourceRange: TimeRange(start: 2, duration: 1))
        ]
        let fillers = DetectFillerWordsUseCase().execute(words: words)
        #expect(fillers.map(\.text) == ["hmm", "Mhm."])
    }

    @Test func detectsRepeatedWords() {
        let words = [
            TranscriptWord(text: "I", sourceRange: TimeRange(start: 0, duration: 1)),
            TranscriptWord(text: "I", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "think", sourceRange: TimeRange(start: 2, duration: 1)),
            TranscriptWord(text: "the", sourceRange: TimeRange(start: 3, duration: 1)),
            TranscriptWord(text: "the", sourceRange: TimeRange(start: 4, duration: 1))
        ]
        let fillers = DetectFillerWordsUseCase().execute(words: words)
        #expect(fillers.map(\.text) == ["I", "the"])
    }
}

@Suite("EDL generation")
struct EDLGenerationTests {
    @Test func edlHasHeaderAndEventWithTimecodes() {
        let asset = MediaAsset(name: "Take A", duration: 2, kind: .video, frameRate: 30)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))]
        )
        let edl = GenerateEDLUseCase().execute(timeline: timeline, assets: [asset], frameRate: 30)
        #expect(edl.contains("TITLE: EditReady Export"))
        #expect(edl.contains("FCM: NON-DROP FRAME"))
        #expect(edl.contains("001  TAKEA     V     C        00:00:00:00 00:00:02:00 00:00:00:00 00:00:02:00"))
        #expect(edl.contains("* FROM CLIP NAME: Take A"))
    }

    @Test func fractionalFrameRatesDoNotAccumulateDrift() {
        let asset = MediaAsset(name: "Clip", duration: 600, kind: .video, frameRate: 23.976)
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 600)),
                TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 1))
            ]
        )
        let edl = GenerateEDLUseCase().execute(timeline: timeline, assets: [asset], frameRate: 23.976)
        #expect(edl.contains("00:09:59:10"))

        let edl2997 = GenerateEDLUseCase().execute(
            timeline: timeline,
            assets: [asset],
            frameRate: 29.97
        )
        #expect(edl2997.contains("00:09:59:12"))
    }

    @Test func audioTrackClipsBecomeAudioEvents() {
        let videoAsset = MediaAsset(name: "Shot", duration: 2, kind: .video, frameRate: 30)
        let audioAsset = MediaAsset(name: "Music", duration: 4, kind: .audio, frameRate: 30)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: videoAsset.id, sourceRange: TimeRange(start: 0, duration: 2))],
            audioTracks: [
                [
                    TimelineAudioClip(
                        assetID: audioAsset.id,
                        sourceRange: TimeRange(start: 1, duration: 2),
                        timelineStart: 3
                    )
                ]
            ]
        )

        let edl = GenerateEDLUseCase().execute(
            timeline: timeline,
            assets: [videoAsset, audioAsset],
            frameRate: 30
        )

        #expect(edl.contains("A     C"))
        #expect(edl.contains("00:00:01:00 00:00:03:00 00:00:03:00 00:00:05:00"))
        #expect(edl.contains("* FROM CLIP NAME: Music"))
    }

    @Test func secondEventStartsWhereFirstEnded() {
        let asset = MediaAsset(name: "Clip", duration: 2, kind: .video, frameRate: 25)
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))
            ]
        )
        let edl = GenerateEDLUseCase().execute(timeline: timeline, assets: [asset], frameRate: 25)
        #expect(edl.contains("002"))
        #expect(edl.contains("00:00:02:00 00:00:04:00"))
    }
}

@Suite("Speech word extraction")
struct SpeechWordExtractionTests {
    @Test func extractsOnlyRunsWithTimeRanges() {
        var text = AttributedString("hello world")
        if let range = text.range(of: "hello") {
            text[range].audioTimeRange = CMTimeRange(
                start: .zero,
                duration: CMTime(seconds: 1, preferredTimescale: 600)
            )
        }
        let words = TranscriptWordExtractor.words(from: text)
        #expect(words.count == 1)
        #expect(words[0].text == "hello")
        #expect(words[0].sourceRange == TimeRange(start: 0, duration: 1))
    }
}
