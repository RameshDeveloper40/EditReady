import Foundation
import Testing
@testable import EditReady

@Suite("Editor agent actions")
@MainActor
struct EditorAgentActionsTests {
    private func makeLoadedViewModel(_ harness: TestHarness) async -> EditorViewModel {
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func selectMediaUsesOneBasedPositions() async {
        let harness = TestHarness()
        let first = MediaAsset(name: "First", duration: 2, kind: .video)
        let second = MediaAsset(name: "Second", duration: 3, kind: .video)
        harness.mediaLibrary.assets = [first, second]
        let viewModel = await makeLoadedViewModel(harness)

        #expect(viewModel.selectMedia(at: 1) == .performed)
        #expect(viewModel.selectedAssetID == first.id)
        #expect(viewModel.selectMedia(at: 2) == .performed)
        #expect(viewModel.selectedAssetID == second.id)
        #expect(viewModel.selectMedia(at: 0) == .skipped("There is no media at position 0."))
        #expect(viewModel.selectMedia(at: 3) == .skipped("There is no media at position 3."))
        viewModel.tearDown()
    }

    @Test func removeMediaPrefersAnExactNameMatch() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [
            MediaAsset(name: "Beach Day", duration: 2, kind: .video),
            MediaAsset(name: "Beach Night", duration: 2, kind: .video)
        ]
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.removeMedia(named: "beach day")

        #expect(outcome == .performed)
        #expect(viewModel.assets.map(\.name) == ["Beach Night"])
        viewModel.tearDown()
    }

    @Test func removeMediaRejectsAmbiguousAndMissingNames() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [
            MediaAsset(name: "Beach Day", duration: 2, kind: .video),
            MediaAsset(name: "Beach Night", duration: 2, kind: .video)
        ]
        let viewModel = await makeLoadedViewModel(harness)

        #expect(
            await viewModel.removeMedia(named: "Beach")
                == .skipped("Several media match \"Beach\". Be more specific.")
        )
        #expect(
            await viewModel.removeMedia(named: "Desert")
                == .skipped("No media named \"Desert\" in the project.")
        )
        #expect(viewModel.assets.count == 2)
        viewModel.tearDown()
    }

    @Test func removeMediaAcceptsASinglePartialMatch() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Beach Day", duration: 2, kind: .video)]
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.removeMedia(named: "beach")

        #expect(outcome == .performed)
        #expect(viewModel.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func removeMediaRefusesMediaUsedOnTheTimeline() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Used", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(asset)

        let outcome = await viewModel.removeMedia(named: "Used")

        #expect(outcome == .skipped("Remove Used from the timeline first."))
        #expect(viewModel.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func addClipOnlyMatchesVideoMedia() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Song", duration: 4, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)

        let missing = await viewModel.addClip(named: "Song")
        #expect(missing == .skipped("No video named \"Song\" in the project."))
        #expect(viewModel.timeline.isEmpty)

        harness.mediaLibrary.assets = [MediaAsset(name: "Shot", duration: 4, kind: .video)]
        await viewModel.load()
        let added = await viewModel.addClip(named: "shot")
        #expect(added == .performed)
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test
    func addAudioClampsToTheVideoExtent() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 5, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 3)

        let outcome = await viewModel.addAudio(named: "Music")

        #expect(outcome == .performed)
        #expect(viewModel.timeline.audioTracks[0][0].timelineStart == 3)
        #expect(viewModel.timeline.audioTracks[0][0].sourceRange.duration == 1)
        viewModel.tearDown()
    }

    @Test func addAudioSkipsWhenEveryTrackIsOccupied() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 5, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        await viewModel.addAudio(named: "Music")

        let outcome = await viewModel.addAudio(named: "Music")

        #expect(outcome == .skipped("Every audio track is occupied at the playhead."))
        viewModel.tearDown()
    }

    @Test func splitAtRejectsNegativeSeconds() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))

        let outcome = await viewModel.splitAt(seconds: -1)

        #expect(outcome == .skipped("There is nothing at -1.0s to split."))
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func seekPlayheadRejectsNegativeSeconds() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))

        let outcome = viewModel.seekPlayhead(seconds: -0.5)

        #expect(outcome == .skipped("The playhead can only move between 0s and 4.0s."))
        #expect(viewModel.playheadSeconds == 0)
        viewModel.tearDown()
    }

    @Test func resetClipColorRequiresASelection() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.resetClipColor()

        #expect(outcome == .skipped("Select a clip first."))
        viewModel.tearDown()
    }

    @Test func colorChangesApplyToTheSelectedClip() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        #expect(await viewModel.setClipContrast(value: 1.4) == .performed)
        #expect(await viewModel.setClipSaturation(value: 0.6) == .performed)
        #expect(await viewModel.setClipTemperature(value: 20) == .performed)

        let correction = viewModel.timeline.clips[0].colorCorrection
        #expect(correction.contrast == 1.4)
        #expect(correction.saturation == 0.6)
        #expect(correction.temperature == 20)
        viewModel.tearDown()
    }

    @Test func cinematicPresetAppliesAndHighlightsSelectedClip() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        let clipID = viewModel.timeline.clips[0].id
        viewModel.selectClip(id: clipID)

        let outcome = await viewModel.perform(.applyColorCorrectionPreset(preset: .cinematic))

        #expect(outcome == .performed)
        #expect(viewModel.timeline.clips[0].colorCorrection == ColorCorrectionPreset.cinematic.correction)
        #expect(viewModel.agentEditedClipID == clipID)
        viewModel.tearDown()
    }

    @Test func measureSelectedClipScopeStoresHistogramAndMeans() async {
        let harness = TestHarness()
        harness.frameColorStatisticsProvider.defaultStatistics = ColorStatistics(
            meanRed: 0.6, meanGreen: 0.4, meanBlue: 0.2,
            luminanceHistogram: [0.5, 0.25]
        )
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        await viewModel.measureSelectedClipScope()

        #expect(viewModel.selectedClipScope?.luminanceHistogram == [0.5, 0.25])
        #expect(viewModel.selectedClipScope?.meanRed == 0.6)
        viewModel.tearDown()
    }

    @Test func moveSelectedAudioClipRequiresASelection() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.moveSelectedAudioClip(seconds: 1)

        #expect(outcome == .skipped("Select an audio clip first."))
        viewModel.tearDown()
    }

    @Test func moveSelectedAudioClipRejectsNoOpAndOverlap() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 2, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAudioAssetToTimeline(harness.mediaLibrary.assets[0])
        viewModel.seek(to: 2)
        await viewModel.addAudioAssetToTimeline(harness.mediaLibrary.assets[0])
        let firstID = viewModel.timeline.audioTracks[0][0].id
        viewModel.selectAudioClip(id: firstID)

        #expect(
            await viewModel.moveSelectedAudioClip(seconds: 0)
                == .skipped("The audio clip is already at that position.")
        )
        #expect(
            await viewModel.moveSelectedAudioClip(seconds: 1)
                == .skipped("Audio clips cannot overlap on the same track.")
        )
        #expect(await viewModel.moveSelectedAudioClip(seconds: 6) == .performed)
        #expect(viewModel.timeline.audioClip(id: firstID)?.timelineStart == 6)
        viewModel.tearDown()
    }

    @Test func trimSelectedAudioClipRequiresASelection() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.trimSelectedAudioClip(edge: .trailing, seconds: 1)

        #expect(outcome == .skipped("Select an audio clip first."))
        viewModel.tearDown()
    }

    @Test func trimSelectedAudioClipReportsWhenNothingChanged() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 4, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAudioAssetToTimeline(harness.mediaLibrary.assets[0])

        let outcome = await viewModel.trimSelectedAudioClip(edge: .leading, seconds: -1)

        #expect(
            outcome == .skipped("The audio clip cannot be trimmed further in that direction.")
        )
        viewModel.tearDown()
    }

    @Test func deleteAudioTrackValidatesIndexAndLastTrack() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        #expect(
            await viewModel.deleteAudioTrack(index: 5)
                == .skipped("There is no audio track 5.")
        )
        #expect(
            await viewModel.deleteAudioTrack(index: 1)
                == .skipped("The timeline needs at least one audio track.")
        )
        viewModel.tearDown()
    }

    @Test func descriptionsReportTheProjectState() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 4, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 4))]
        )
        let viewModel = await makeLoadedViewModel(harness)

        #expect(viewModel.timelineDescription().contains("1 video clip"))
        #expect(viewModel.mediaDescription().contains("Clip"))
        #expect(viewModel.transcriptDescription() == "No transcript yet. Transcribe media first.")
        viewModel.tearDown()
    }

    @Test func currentAgentReferencesFollowTheSelection() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [
            MediaAsset(name: "Video", duration: 4, kind: .video),
            MediaAsset(name: "Music", duration: 4, kind: .audio)
        ]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(harness.mediaLibrary.assets[0])
        await viewModel.addAudioAssetToTimeline(harness.mediaLibrary.assets[1])

        let clipID = viewModel.timeline.clips[0].id
        viewModel.selectClip(id: clipID)
        let clipReferences = viewModel.currentAgentReferences()
        #expect(clipReferences.contains { reference in
            if case .clip(let id, _, _) = reference { return id == clipID }
            return false
        })
        #expect(clipReferences.contains { reference in
            if case .playhead = reference { return true }
            return false
        })

        let audioID = viewModel.timeline.audioTracks[0][0].id
        viewModel.selectAudioClip(id: audioID)
        let audioReferences = viewModel.currentAgentReferences()
        #expect(audioReferences.contains { reference in
            if case .audioClip(let id, _, _) = reference { return id == audioID }
            return false
        })

        _ = await viewModel.addTitle(text: "Headline")
        let titleID = viewModel.timeline.titles[0].id
        viewModel.selectTitle(id: titleID)
        let titleReferences = viewModel.currentAgentReferences()
        #expect(titleReferences.contains { reference in
            if case .title(let id, _, _) = reference { return id == titleID }
            return false
        })
        viewModel.tearDown()
    }

    @Test func agentReferenceWrapsAWord() {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        let word = TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 2))

        let reference = viewModel.agentReference(for: word)

        #expect(reference == .transcriptWord(wordID: word.id, text: "hello", range: word.sourceRange))
        viewModel.tearDown()
    }

    @Test func agentMentionCandidatesListProjectAssetsAndClips() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(asset)

        let mentions = viewModel.agentMentionCandidates()

        #expect(mentions.first?.kind == .project)
        #expect(mentions.first?.label == viewModel.projectName)
        #expect(mentions.filter { $0.kind == .asset }.count == 1)
        #expect(mentions.filter { $0.kind == .clip }.count == 1)
        #expect(mentions.filter { $0.kind == .clip }.first?.label == "Clip 1")
        viewModel.tearDown()
    }

    @Test func addAudioReportsATrackOccupiedJustAheadOfThePlayhead() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 5, kind: .audio)]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 0.5)
        await viewModel.addAudioAssetToTimeline(harness.mediaLibrary.assets[0])
        viewModel.seek(to: 0)

        let outcome = await viewModel.addAudio(named: "Music")

        #expect(outcome == .skipped("That audio track is already occupied at the playhead."))
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }
}
