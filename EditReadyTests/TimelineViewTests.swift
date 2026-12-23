import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Timeline view")
@MainActor
struct TimelineViewTests {
    private func render(_ viewModel: EditorViewModel) {
        ViewHost.render(
            TimelineView(viewModel: viewModel),
            size: CGSize(width: 1200, height: 420)
        )
    }

    private func waitUntil(_ condition: @escaping () -> Bool) async {
        for _ in 0..<2000 where !condition() {
            await Task.yield()
        }
    }

    @Test func rendersEmptyTimeline() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        render(viewModel)

        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.timeline.audioTracks.count == 1)
        viewModel.tearDown()
    }

    @Test func rendersClipsAudioAndTitles() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Take 1", duration: 4, kind: .video)
        let audio = MediaAsset(name: "Music", duration: 3, kind: .audio)
        harness.mediaLibrary.assets = [video, audio]
        harness.waveformService.peaks = [0.2, 0.6, 0.9, 0.3]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.addTitle(style: .dataCard)
        await viewModel.addAudioTrack()

        render(viewModel)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.audioTracks.count == 2)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.titles.count == 1)
        viewModel.tearDown()
    }

    @Test func rendersSelectionsAndExportRange() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Take 1", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)
        viewModel.exportRange.inPoint = 1
        viewModel.exportRange.outPoint = 3

        render(viewModel)

        #expect(viewModel.exportRange.range == TimeRange(start: 1, duration: 2))
        viewModel.tearDown()
    }

    @Test func rendersSelectedAudioClipThenSelectedTitle() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 3, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.addTitle(style: .title)

        viewModel.selectAudioClip(id: viewModel.timeline.audioTracks[0][0].id)
        render(viewModel)

        viewModel.selectTitle(id: viewModel.timeline.titles[0].id)
        render(viewModel)

        #expect(viewModel.selectedTitleID == viewModel.timeline.titles[0].id)
        viewModel.tearDown()
    }

    @Test func rendersLongTimelineWithUnknownAssetNames() async {
        let harness = TestHarness()
        harness.timelineRepository.timeline = Timeline(
            clips: (0..<6).map { index in
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: Double(index + 1)))
            },
            audioTracks: [
                [
                    TimelineAudioClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2), timelineStart: 0),
                    TimelineAudioClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 3), timelineStart: 5)
                ],
                []
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        render(viewModel)

        #expect(viewModel.timeline.clips.count == 6)
        #expect(viewModel.timeline.duration == 21)
        viewModel.tearDown()
    }

    @Test func rendersZeroDurationTimeline() async {
        let harness = TestHarness()
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 0))]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        render(viewModel)

        #expect(viewModel.timeline.duration == 0)
        viewModel.tearDown()
    }

    @Test func rendersMultiTrackTimelineWithWaveformsAndMultiSelection() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Take 1", duration: 4, kind: .video)
        let firstAudio = MediaAsset(name: "Music", duration: 3, kind: .audio)
        let secondAudio = MediaAsset(name: "VO", duration: 2, kind: .audio)
        harness.mediaLibrary.assets = [video, firstAudio, secondAudio]
        harness.waveformService.peaks = [0.2, 0.6, 0.9, 0.3]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(video)
        await viewModel.addAssetToTimeline(video)
        await viewModel.addAssetToTimeline(video)
        await viewModel.addAudioAssetToTimeline(firstAudio)
        await viewModel.addAudioTrack()
        await viewModel.addAudioAssetToTimeline(secondAudio)
        await viewModel.addTitle(style: .lowerThird)
        await viewModel.addTitle(style: .dataCard)
        viewModel.selectAllClips()
        viewModel.seek(to: 5)

        render(viewModel)

        #expect(viewModel.timeline.clips.count == 2)
        #expect(viewModel.timeline.audioTracks.count == 2)
        #expect(viewModel.timeline.audioTracks.allSatisfy { $0.count == 1 })
        #expect(viewModel.timeline.titles.count == 2)
        #expect(viewModel.selectedClipIDs.count == 2)
        #expect(viewModel.waveform(for: viewModel.timeline.clips[0]) != nil)
        #expect(viewModel.waveform(for: viewModel.timeline.audioTracks[0][0]) != nil)
        viewModel.tearDown()
    }

    @Test func rendersAudioOnlyTimelineWithEmptyVideoLanes() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 6, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        harness.waveformService.peaks = [0.4, 0.8]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)

        render(viewModel)

        #expect(viewModel.timeline.clips.isEmpty)
        #expect(!viewModel.timeline.audioTracks[0].isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersInPointWithoutCompleteRange() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Take 1", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.seek(to: 2)
        await viewModel.markInAtPlayhead()

        render(viewModel)

        #expect(viewModel.exportRange.inPoint == 2)
        #expect(viewModel.exportRange.range == nil)
        viewModel.tearDown()
    }








}
