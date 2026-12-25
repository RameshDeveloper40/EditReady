import Foundation
import Testing
@testable import EditReady

@Suite("Audio ducking calculation")
struct DuckingDomainTests {
    private let clipRange = TimeRange(start: 2, duration: 10)

    @Test func speechInMiddleDucksOnlyUnderSpeech() {
        let segments = ComputeDuckingUseCase().execute(
            speechRanges: [TimeRange(start: 4, duration: 2)],
            clipRange: clipRange,
            settings: AudioDuckingSettings(duckedVolume: 0.25)
        )
        #expect(segments == [
            DuckingSegment(start: 2, duration: 2, volume: 1),
            DuckingSegment(start: 4, duration: 2, volume: 0.25),
            DuckingSegment(start: 6, duration: 6, volume: 1)
        ])
    }

    @Test func overlappingSpeechRangesMerge() {
        let segments = ComputeDuckingUseCase().execute(
            speechRanges: [TimeRange(start: 3, duration: 2), TimeRange(start: 4.5, duration: 2.5)],
            clipRange: TimeRange(start: 0, duration: 10),
            settings: AudioDuckingSettings(duckedVolume: 0.2)
        )
        #expect(segments == [
            DuckingSegment(start: 0, duration: 3, volume: 1),
            DuckingSegment(start: 3, duration: 4, volume: 0.2),
            DuckingSegment(start: 7, duration: 3, volume: 1)
        ])
    }

    @Test func speechOutsideClipIsIgnored() {
        let segments = ComputeDuckingUseCase().execute(
            speechRanges: [TimeRange(start: 20, duration: 2)],
            clipRange: clipRange,
            settings: .default
        )
        #expect(segments == [DuckingSegment(start: 2, duration: 10, volume: 1)])
    }

    @Test func disabledSettingsKeepFullVolume() {
        let segments = ComputeDuckingUseCase().execute(
            speechRanges: [TimeRange(start: 4, duration: 2)],
            clipRange: clipRange,
            settings: AudioDuckingSettings(isEnabled: false)
        )
        #expect(segments == [DuckingSegment(start: 2, duration: 10, volume: 1)])
    }

    @Test func settingsClampToSupportedRanges() {
        let settings = AudioDuckingSettings(duckedVolume: 2, fadeSeconds: -1)
        #expect(settings.duckedVolume == 1)
        #expect(settings.fadeSeconds == 0)
    }

    @Test func duckingRoundTripsAndLegacyClipDecodesWithoutIt() throws {
        let clip = TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0, duration: 5),
            timelineStart: 1,
            ducking: AudioDuckingSettings(duckedVolume: 0.4)
        )
        let data = try JSONEncoder().encode(clip)
        let decoded = try JSONDecoder().decode(TimelineAudioClip.self, from: data)
        #expect(decoded.ducking?.duckedVolume == 0.4)

        let legacy = #"{"id":"\#(UUID())","assetID":"\#(UUID())","sourceRange":{"start":0,"duration":5},"timelineStart":1}"#
            .data(using: .utf8) ?? Data()
        let legacyClip = try JSONDecoder().decode(TimelineAudioClip.self, from: legacy)
        #expect(legacyClip.ducking == nil)
    }
}

@Suite("Editor ducking actions")
@MainActor
struct EditorDuckingActionTests {
    @Test func toggleDuckingTurnsOnWithDefaultsAndOffAgain() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        let audioClip = TimelineAudioClip(
            assetID: viewModel.timeline.clips[0].assetID,
            sourceRange: TimeRange(start: 0, duration: 4),
            timelineStart: 0
        )
        viewModel.editTimeline { $0.appendAudioClip(audioClip, trackIndex: 0) }

        await viewModel.toggleDucking(forAudioClipID: audioClip.id)
        #expect(viewModel.timeline.audioClip(id: audioClip.id)?.ducking == .default)

        await viewModel.toggleDucking(forAudioClipID: audioClip.id)
        #expect(viewModel.timeline.audioClip(id: audioClip.id)?.ducking == nil)
        viewModel.tearDown()
    }

    @Test func updateDuckingStoresSettingsAndCommitKeepsThem() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        let audioClip = TimelineAudioClip(
            assetID: viewModel.timeline.clips[0].assetID,
            sourceRange: TimeRange(start: 0, duration: 4),
            timelineStart: 0,
            ducking: .default
        )
        viewModel.editTimeline { $0.appendAudioClip(audioClip, trackIndex: 0) }

        viewModel.updateDucking(
            AudioDuckingSettings(duckedVolume: 0.5, fadeSeconds: 0.8),
            forAudioClipID: audioClip.id
        )
        #expect(viewModel.timeline.audioClip(id: audioClip.id)?.ducking?.duckedVolume == 0.5)
        #expect(viewModel.timeline.audioClip(id: audioClip.id)?.ducking?.fadeSeconds == 0.8)

        await viewModel.commitDucking()
        #expect(viewModel.timeline.audioClip(id: audioClip.id)?.ducking?.duckedVolume == 0.5)
        viewModel.tearDown()
    }
}
