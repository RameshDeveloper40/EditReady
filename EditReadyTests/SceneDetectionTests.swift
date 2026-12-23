import Foundation
import Testing
@testable import EditReady

@Suite("Scene detection")
@MainActor
struct SceneDetectionTests {
    @Test func detectsCutInTwoToneMovie() async throws {
        let movieURL = try await TestMovieFactory.makeTwoToneMovie()
        defer { try? FileManager.default.removeItem(at: movieURL) }
        let service = AVSceneDetectionService(mediaLibrary: PipelineMediaLibrary(mediaURL: movieURL))

        let cuts = try await service.detectSceneCuts(in: UUID())

        #expect(cuts.count == 1)
        let cut = try #require(cuts.first)
        #expect(abs(cut - 0.5) < 0.35)
    }

    @Test func flatMovieHasNoCuts() async throws {
        let movieURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: movieURL) }
        let service = AVSceneDetectionService(mediaLibrary: PipelineMediaLibrary(mediaURL: movieURL))

        let cuts = try await service.detectSceneCuts(in: UUID())

        #expect(cuts.isEmpty)
    }

    @Test func detectsCutsThroughResolvedBookmark() async throws {
        let movieURL = try await TestMovieFactory.makeTwoToneMovie()
        defer { try? FileManager.default.removeItem(at: movieURL) }
        let bookmark = try SecurityScopedBookmarks.makeBookmark(for: movieURL)
        let resolvedURL = try SecurityScopedBookmarks.resolve(bookmark)
        let service = AVSceneDetectionService(mediaLibrary: PipelineMediaLibrary(mediaURL: resolvedURL))

        let cuts = try await service.detectSceneCuts(in: UUID())

        #expect(cuts.count == 1)
    }
}

@Suite("Timeline source splitting")
struct TimelineSourceSplitTests {
    @Test func splitSplitsTargetClipPreservingCorrection() {
        let assetID = UUID()
        let correction = ColorCorrection(exposure: 0.5)
        var timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: assetID,
                    sourceRange: TimeRange(start: 0, duration: 4),
                    colorCorrection: correction
                )
            ]
        )
        let clipID = timeline.clips[0].id

        let didSplit = timeline.split(clipID: clipID, atSourceTime: 1)

        #expect(didSplit)
        #expect(timeline.clips.count == 2)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 1))
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 1, duration: 3))
        #expect(timeline.clips.allSatisfy { $0.colorCorrection == correction })
    }

    @Test func splitLeavesOtherClipsUsingSameAssetUntouched() {
        let assetID = UUID()
        var timeline = Timeline(
            clips: [
                TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 4)),
                TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 4))
            ]
        )
        let targetID = timeline.clips[1].id

        let didSplit = timeline.split(clipID: targetID, atSourceTime: 2)

        #expect(didSplit)
        #expect(timeline.clips.count == 3)
        #expect(timeline.clips[0].id != targetID)
        #expect(timeline.clips[0].sourceRange == TimeRange(start: 0, duration: 4))
        #expect(timeline.clips[1].id == targetID)
        #expect(timeline.clips[1].sourceRange == TimeRange(start: 0, duration: 2))
    }

    @Test func splitRejectsUnknownClipAndEdges() {
        let assetID = UUID()
        var timeline = Timeline(
            clips: [TimelineClip(assetID: assetID, sourceRange: TimeRange(start: 0, duration: 4))]
        )
        let clipID = timeline.clips[0].id

        let unknownClip = timeline.split(clipID: UUID(), atSourceTime: 1)
        let atEdge = timeline.split(clipID: clipID, atSourceTime: 0)
        let outOfRange = timeline.split(clipID: clipID, atSourceTime: 10)
        #expect(!unknownClip)
        #expect(!atEdge)
        #expect(!outOfRange)
        #expect(timeline.clips.count == 1)
    }
}

@Suite("Scene detection editor flow")
@MainActor
struct SceneDetectionEditorFlowTests {
    private struct SceneDetectionTestError: LocalizedError {
        var errorDescription: String? { "Scene detection failed" }
    }

    private func makeLoadedViewModel(harness: TestHarness) async -> EditorViewModel {
        harness.mediaLibrary.assets = [MediaAsset(name: "Shot", duration: 8, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: harness.mediaLibrary.assets[0].id,
                    sourceRange: TimeRange(start: 0, duration: 8)
                )
            ]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func detectingScenesSplitsSelectedClip() async {
        let harness = TestHarness()
        harness.sceneDetectionService.cuts = [2, 5]
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        await viewModel.detectScenesForSelectedClip()

        #expect(viewModel.timeline.clips.count == 3)
        #expect(viewModel.timeline.clips.map(\.sourceRange.start) == [0, 2, 5])
        #expect(harness.timelineRepository.timeline.clips.count == 3)
        viewModel.tearDown()
    }

    @Test func noDetectedScenesIsReported() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        await viewModel.detectScenesForSelectedClip()

        #expect(viewModel.noticeMessage == "No scene changes detected in this clip.")
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func detectionWithoutSelectionIsReported() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness: harness)

        await viewModel.detectScenesForSelectedClip()

        #expect(viewModel.noticeMessage == "Select a video clip on the timeline first.")
        viewModel.tearDown()
    }

    @Test func cutsOutsideTheClipAreNotSplit() async {
        let harness = TestHarness()
        harness.sceneDetectionService.cuts = [100]
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        await viewModel.detectScenesForSelectedClip()

        #expect(viewModel.noticeMessage == "No scene changes could be split in this clip.")
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func detectionFailureIsReported() async {
        let harness = TestHarness()
        harness.sceneDetectionService.error = SceneDetectionTestError()
        let viewModel = await makeLoadedViewModel(harness: harness)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        await viewModel.detectScenesForSelectedClip()

        #expect(viewModel.errorMessage == "Scene detection failed")
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }
}
