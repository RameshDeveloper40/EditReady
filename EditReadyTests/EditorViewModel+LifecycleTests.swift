import Foundation
import Testing
@testable import EditReady

private struct EditorLifecycleFailure: LocalizedError {
    var errorDescription: String? { "Lifecycle failure" }
}

private struct EditorInjectedFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

@MainActor
final class SelectiveMediaLibrary: MediaLibraryRepository {
    private let base: StubMediaLibrary
    var failingImportPath: String?
    var urlError: Error?
    var deleteError: Error?

    init(base: StubMediaLibrary) {
        self.base = base
    }

    @MainActor
    func importMedia(from url: URL) async throws -> MediaAsset {
        if let failingImportPath, url.path == failingImportPath {
            throw EditorInjectedFailure(message: "Import failed")
        }
        return try await base.importMedia(from: url)
    }

    @MainActor
    func loadMedia() async throws -> [MediaAsset] {
        try await base.loadMedia()
    }

    @MainActor
    func url(for assetID: UUID) async throws -> URL {
        if let urlError { throw urlError }
        return try await base.url(for: assetID)
    }

    @MainActor
    func delete(assetID: UUID) async throws {
        if let deleteError { throw deleteError }
        try await base.delete(assetID: assetID)
    }
}

@MainActor
private final class FailingTranscriptDeletionRepository: TranscriptRepository {
    private let base: StubTranscriptRepository
    var deleteError: Error?

    init(base: StubTranscriptRepository) {
        self.base = base
    }

    @MainActor
    func loadTranscripts() async throws -> [UUID: [TranscriptWord]] {
        try await base.loadTranscripts()
    }

    @MainActor
    func save(_ words: [TranscriptWord], for assetID: UUID) async throws {
        try await base.save(words, for: assetID)
    }

    @MainActor
    func deleteTranscript(for assetID: UUID) async throws {
        if let deleteError { throw deleteError }
        try await base.deleteTranscript(for: assetID)
    }
}

@MainActor
private final class SuspendedTranscriptionService: TranscriptionService {
    private var continuation: CheckedContinuation<[TranscriptWord], Error>?

    func transcribe(assetID: UUID) async throws -> [TranscriptWord] {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func finish(with words: [TranscriptWord]) {
        continuation?.resume(returning: words)
        continuation = nil
    }
}

@MainActor
func makeInjectedEditorViewModel(
    _ harness: TestHarness,
    mediaLibrary: (any MediaLibraryRepository)? = nil,
    transcriptRepository: (any TranscriptRepository)? = nil,
    transcriptionService: (any TranscriptionService)? = nil,
    exportService: (any TimelineExportService)? = nil
) -> EditorViewModel {
    let library: any MediaLibraryRepository = mediaLibrary ?? harness.mediaLibrary
    let transcripts: any TranscriptRepository = transcriptRepository ?? harness.transcriptRepository
    let transcription: any TranscriptionService = transcriptionService ?? harness.transcriptionService
    let exporter: any TimelineExportService = exportService ?? harness.exportService
    return EditorViewModel(
        importMediaUseCase: ImportMediaUseCase(mediaLibrary: library),
        loadProjectUseCase: LoadProjectUseCase(
            mediaLibrary: library,
            timelineRepository: harness.timelineRepository,
            settingsRepository: harness.settingsRepository
        ),
        saveTimelineUseCase: SaveTimelineUseCase(timelineRepository: harness.timelineRepository),
        removeMediaUseCase: RemoveMediaUseCase(mediaLibrary: library),
        resolveMediaURLUseCase: ResolveMediaURLUseCase(mediaLibrary: library),
        renameProjectUseCase: RenameProjectUseCase(settingsRepository: harness.settingsRepository),
        saveCanvasUseCase: SaveCanvasUseCase(settingsRepository: harness.settingsRepository),
        saveCaptionStylesUseCase: SaveCaptionStylesUseCase(settingsRepository: harness.settingsRepository),
        projectSettingsRepository: harness.settingsRepository,
        loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase(repository: harness.shortcutSettingsRepository),
        saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase(repository: harness.shortcutSettingsRepository),
        timelineVersionRepository: harness.timelineVersionRepository,
        exportHistoryRepository: harness.exportHistoryRepository,
        transcriptRepository: transcripts,
        playbackService: harness.playbackService,
        exportService: exporter,
        motionGraphicsExportService: harness.motionGraphicsExportService,
        transcriptionService: transcription,
        documentExportService: harness.documentExportService,
        thumbnailService: harness.thumbnailService,
        waveformService: harness.waveformService,
        generationConfigurationStore: harness.generationConfigurationStore,
        generationProviderFactory: harness.generationProviderFactory,
        generationApprovalRepository: harness.generationApprovalRepository,
        stillImageMaterializer: harness.stillImageMaterializer,
        sceneDetectionService: harness.sceneDetectionService,
        frameColorStatisticsProvider: harness.frameColorStatisticsProvider,
        loadSpeechScriptUseCase: LoadSpeechScriptUseCase(settingsRepository: harness.settingsRepository),
        saveSpeechScriptUseCase: SaveSpeechScriptUseCase(settingsRepository: harness.settingsRepository)
    )
}

@MainActor
private final class ControllableExportService: TimelineExportService {
    private var continuations: [CheckedContinuation<URL, Error>] = []
    private(set) var startedExports = 0

    var hasPendingExport: Bool { !continuations.isEmpty }

    func export(
        timeline: Timeline,
        captions: [CaptionCue],
        captionStyles: CaptionStyleSettings,
        range: TimeRange?,
        target: ExportTarget,
        canvas: CanvasSize,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL {
        startedExports += 1
        return try await withCheckedThrowingContinuation { continuation in
            continuations.append(continuation)
        }
    }

    func finishNextExport(with url: URL) {
        guard !continuations.isEmpty else { return }
        continuations.removeFirst().resume(returning: url)
    }
}

@MainActor
private final class CompletionFlag {
    var isComplete = false
}

@MainActor
private func waitUntil(_ condition: () -> Bool, maxYields: Int = 5000) async -> Bool {
    for _ in 0..<maxYields {
        if condition() { return true }
        await Task.yield()
    }
    return condition()
}

@Suite("Editor view model lifecycle")
@MainActor
struct EditorViewModelLifecycleTests {
    private func makeLoadedViewModel(_ harness: TestHarness) async -> EditorViewModel {
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func transcriptAssetNameFallsBackAndFollowsTranscription() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = await makeLoadedViewModel(harness)
        #expect(viewModel.transcriptAssetName == "Transcript")

        await viewModel.transcribe(asset)

        #expect(viewModel.transcriptAssetName == "Interview")
        viewModel.tearDown()
    }

    @Test func captionStyleSettingsCanBeEdited() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        let preset = CaptionStylePreset.bold

        viewModel.editCaptionStyleSettings { $0.defaultStyle = CaptionStyle(preset: preset) }

        #expect(viewModel.captionStyle(for: nil) == CaptionStyle(preset: preset))
        viewModel.tearDown()
    }

    @Test func noticesCanBeCleared() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        viewModel.presentNotice("Something happened")
        #expect(viewModel.noticeMessage == "Something happened")

        viewModel.clearNotice()

        #expect(viewModel.noticeMessage == nil)
        viewModel.tearDown()
    }

    @Test func automaticSnapshotTracksTimelineChanges() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 1, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = await makeLoadedViewModel(harness)

        viewModel.rememberAutomaticSnapshot(nil)
        #expect(!viewModel.isTimelineAtAutomaticSnapshot())

        await viewModel.addAssetToTimeline(asset)
        #expect(viewModel.isTimelineAtAutomaticSnapshot())
        #expect(harness.timelineVersionRepository.savedVersions.count == 1)
        viewModel.tearDown()
    }

    @Test func exportQueueRunIsOnlyClearedByItsOwnIdentifier() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        let task = Task {}
        let runID = viewModel.beginExportQueueRun(task)
        #expect(viewModel.runningExportQueueTask != nil)

        viewModel.endExportQueueRun(UUID())
        #expect(viewModel.runningExportQueueTask != nil)

        viewModel.endExportQueueRun(runID)
        #expect(viewModel.runningExportQueueTask == nil)
        viewModel.tearDown()
    }

    @Test func addingAudioToAMissingTrackShowsAnError() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.addAudioAssetToTimeline(
            MediaAsset(name: "Music", duration: 2, kind: .audio),
            trackIndex: 9
        )

        #expect(viewModel.errorMessage == "That audio track no longer exists.")
        #expect(viewModel.timeline.allAudioClips.isEmpty)
        viewModel.tearDown()
    }

    @Test func movingAudioClipToTheSamePositionIsANoOp() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAudioAssetToTimeline(MediaAsset(name: "Music", duration: 2, kind: .audio))
        let clipID = viewModel.timeline.audioTracks[0][0].id

        await viewModel.moveAudioClip(id: clipID, toTimelineStart: 0)

        #expect(viewModel.timeline.audioClip(id: clipID)?.timelineStart == 0)
        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func movingAnUnknownAudioClipDoesNothing() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        #expect(!viewModel.canMoveAudioClip(id: UUID(), toTimelineStart: 1))
        await viewModel.moveAudioClip(id: UUID(), toTimelineStart: 1)

        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func splittingAudioWithoutSelectionIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.splitAudioAtPlayhead()

        #expect(outcome == .skipped("Nothing to split at the playhead."))
        viewModel.tearDown()
    }

    @Test func removingAnOutOfRangeAudioTrackDoesNothing() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.removeAudioTrack(at: 5)

        #expect(viewModel.timeline.audioTracks.count == 1)
        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func deletingAnEmptySelectionRecordsNoHistory() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.deleteClips(ids: [])

        #expect(!viewModel.canUndo)
        viewModel.tearDown()
    }

    @Test func trimmingWithoutSelectionIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.trimSelectedClip(edge: .trailing, by: -1)

        #expect(outcome == .skipped("Select a video clip first."))
        viewModel.tearDown()
    }

    @Test func transcriptLoadFailureSurfacesAnError() async {
        let harness = TestHarness()
        harness.transcriptRepository.loadError = EditorLifecycleFailure()

        let viewModel = await makeLoadedViewModel(harness)

        #expect(viewModel.errorMessage == "Lifecycle failure")
        viewModel.tearDown()
    }

    @Test func transcriptSaveFailureSurfacesAnErrorButKeepsWords() async {
        let harness = TestHarness()
        harness.transcriptRepository.saveError = EditorLifecycleFailure()
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.transcribe(asset)

        #expect(viewModel.errorMessage == "Lifecycle failure")
        #expect(viewModel.transcripts[asset.id]?.count == 1)
        viewModel.tearDown()
    }

    @Test func thumbnailFailureDoesNotSurfaceAnAlert() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "A", duration: 1, kind: .video)]
        harness.thumbnailService.error = EditorLifecycleFailure()

        let viewModel = await makeLoadedViewModel(harness)

        #expect(viewModel.thumbnails.isEmpty)
        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func deletingAnUnknownWordDoesNothing() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.transcribe(asset)
        let before = viewModel.timeline

        await viewModel.deleteWord(assetID: asset.id, wordID: UUID())

        #expect(viewModel.timeline == before)
        viewModel.tearDown()
    }

    @Test func removingFillersWithoutATranscriptIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.removeFillerWords(assetID: UUID())

        #expect(outcome == .skipped("Transcribe media first."))
        viewModel.tearDown()
    }

    @Test func cancellingWhenNoExportRunsResetsState() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        viewModel.cancelExport()

        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }

    @Test func togglingAnUnselectedClipSelectsIt() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        let clipID = viewModel.timeline.clips[0].id

        viewModel.toggleClipSelection(id: clipID)

        #expect(viewModel.selectedClipIDs == [clipID])
        viewModel.tearDown()
    }

    @Test func newProjectSurfacesRenameFailure() async {
        let harness = TestHarness()
        harness.settingsRepository.saveError = EditorInjectedFailure(message: "Rename failed")
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.newProject()

        #expect(viewModel.errorMessage == "Rename failed")
        #expect(viewModel.timeline.isEmpty)
        viewModel.tearDown()
    }

    @Test func removingMediaWhenTranscriptDeletionFailsReportsError() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let transcripts = FailingTranscriptDeletionRepository(base: harness.transcriptRepository)
        transcripts.deleteError = EditorInjectedFailure(message: "Transcript delete failed")
        let viewModel = makeInjectedEditorViewModel(harness, transcriptRepository: transcripts)
        await viewModel.load()

        await viewModel.removeAsset(asset)

        #expect(viewModel.errorMessage == "Transcript delete failed")
        #expect(viewModel.assets.isEmpty)
        #expect(harness.mediaLibrary.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func removingMediaWhenTheLibraryDeleteFailsReportsError() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let library = SelectiveMediaLibrary(base: harness.mediaLibrary)
        library.deleteError = EditorInjectedFailure(message: "Media delete failed")
        let viewModel = makeInjectedEditorViewModel(harness, mediaLibrary: library)
        await viewModel.load()

        await viewModel.removeAsset(asset)

        #expect(viewModel.errorMessage == "Media delete failed")
        #expect(viewModel.assets.count == 1)
        #expect(harness.mediaLibrary.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func mediaURLFailureReportsErrorAndReturnsNil() async {
        let harness = TestHarness()
        let library = SelectiveMediaLibrary(base: harness.mediaLibrary)
        library.urlError = EditorInjectedFailure(message: "Media URL unavailable")
        let viewModel = makeInjectedEditorViewModel(harness, mediaLibrary: library)
        await viewModel.load()

        let url = await viewModel.mediaURL(for: MediaAsset(name: "A", duration: 1, kind: .video))

        #expect(url == nil)
        #expect(viewModel.errorMessage == "Media URL unavailable")
        viewModel.tearDown()
    }

    @Test func removingMediaUsedByAVersionAudioTrackIsRefused() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineVersionRepository.versions = [
            TimelineVersion(
                kind: .automatic,
                timeline: Timeline(
                    clips: [],
                    audioTracks: [[TimelineAudioClip(
                        assetID: asset.id,
                        sourceRange: TimeRange(start: 0, duration: 1),
                        timelineStart: 0
                    )]]
                )
            )
        ]
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.removeAsset(asset)

        #expect(viewModel.errorMessage == "This media is used on the timeline. Remove its clips first.")
        #expect(harness.mediaLibrary.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func deletingWithoutASelectionIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.deleteSelectedClip()

        #expect(outcome == .skipped("Select a clip, audio clip or title first."))
        viewModel.tearDown()
    }

    @Test func movingWithoutASelectionIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.moveSelectedClip(offset: 1)

        #expect(outcome == .skipped("Select a clip first."))
        viewModel.tearDown()
    }

    @Test func addingAudioToAnOccupiedTrackReportsOverlap() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        await viewModel.addAudioAssetToTimeline(audio)

        await viewModel.addAudioAssetToTimeline(audio, trackIndex: 0)

        #expect(viewModel.errorMessage == "That audio track is already occupied at the playhead.")
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }

    @Test func redoWithoutHistoryIsSkipped() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.redo()

        #expect(outcome == .skipped("Nothing to redo."))
        viewModel.tearDown()
    }

    @Test func playingFromTheTimelineEndRestartsAtZero() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        viewModel.seek(to: 2)

        viewModel.togglePlayback()

        #expect(viewModel.playheadSeconds == 0)
        viewModel.tearDown()
    }

    @Test func transcribingWhileTranscriptionRunsIsSkipped() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let transcription = SuspendedTranscriptionService()
        let viewModel = makeInjectedEditorViewModel(harness, transcriptionService: transcription)
        await viewModel.load()
        viewModel.selectAsset(asset)

        let running = Task { await viewModel.transcribeSelectedAsset() }
        for _ in 0..<1000 where !viewModel.isTranscribing {
            await Task.yield()
        }
        #expect(viewModel.isTranscribing)
        let outcome = await viewModel.transcribeSelectedAsset()

        #expect(outcome == .skipped("Transcription is already running."))
        transcription.finish(with: [])
        _ = await running.value
        #expect(!viewModel.isTranscribing)
        viewModel.tearDown()
    }

    @Test func cleanupWithoutMediaIsUnavailable() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)

        let outcome = await viewModel.removeFillerWordsFromTranscript()

        #expect(outcome == .skipped("Select a media item first."))
        viewModel.tearDown()
    }

    @Test func cleanupUsesAnAlreadyLoadedTranscript() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptRepository.transcripts = [
            asset.id: [TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))]
        ]
        let viewModel = await makeLoadedViewModel(harness)
        #expect(viewModel.transcriptAssetID == nil)

        let target = await viewModel.transcriptAssetForCleanup()

        #expect(target == .asset(asset.id))
        #expect(viewModel.transcriptAssetID == asset.id)
        viewModel.tearDown()
    }

    @Test func cleanupReportsTranscriptionFailure() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "A", duration: 4, kind: .video)]
        harness.transcriptionService.error = EditorInjectedFailure(message: "Transcription failed")
        let viewModel = await makeLoadedViewModel(harness)

        let target = await viewModel.transcriptAssetForCleanup()

        #expect(target == .unavailable("Transcription failed"))
        #expect(viewModel.errorMessage == "Transcription failed")
        viewModel.tearDown()
    }

    @Test func cleanupTranscribesTheSelectedAsset() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let viewModel = await makeLoadedViewModel(harness)
        viewModel.selectAsset(asset)
        #expect(viewModel.transcriptAssetID == nil)

        let target = await viewModel.transcriptAssetForCleanup()

        #expect(target == .asset(asset.id))
        #expect(viewModel.transcripts[asset.id]?.count == 1)
        viewModel.tearDown()
    }

    @Test func exportingAnEDLWhenTheWriteFailsReportsError() async {
        let harness = TestHarness()
        harness.documentExportService.error = EditorInjectedFailure(message: "EDL write failed")
        let viewModel = await makeLoadedViewModel(harness)
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))

        await viewModel.exportEDL(to: URL(fileURLWithPath: "/tmp/edit.edl"))

        #expect(viewModel.errorMessage == "EDL write failed")
        viewModel.tearDown()
    }

    @Test func exportingAnEDLForAnUnknownAssetUsesTheDefaultFrameRate() async {
        let harness = TestHarness()
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.exportEDL(to: URL(fileURLWithPath: "/tmp/edit.edl"))

        let written = harness.documentExportService.writtenTexts.first ?? ""
        #expect(written.contains("FROM CLIP NAME: Clip"))
        #expect(written.contains("00:00:01:00"))
        viewModel.tearDown()
    }

    @Test func noticesClearThemselvesAfterTheDelay() async {
        let harness = TestHarness()
        let viewModel = await makeLoadedViewModel(harness)
        viewModel.presentNotice("Temporary notice")
        #expect(viewModel.noticeMessage == "Temporary notice")

        try? await Task.sleep(for: .seconds(6))

        let deadline = Date().addingTimeInterval(60)
        while viewModel.noticeMessage != nil, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(500))
        }

        #expect(viewModel.noticeMessage == nil)
        viewModel.tearDown()
    }

    @Test func cancellingAnExportBeforeItFinishesLeavesStateIdle() async {
        let harness = TestHarness()
        let exportService = ControllableExportService()
        let viewModel = makeInjectedEditorViewModel(harness, exportService: exportService)
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        let destination = URL(fileURLWithPath: "/tmp/Cancelled.mp4")

        viewModel.startExport(to: destination, includeCaptions: false)
        #expect(await waitUntil { exportService.startedExports == 1 })
        viewModel.cancelExport()
        exportService.finishNextExport(with: destination)
        #expect(await waitUntil { !exportService.hasPendingExport })
        for _ in 0..<50 { await Task.yield() }

        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }

    @Test func aWaitingRunLeavesANewQueueDrainAlone() async {
        let harness = TestHarness()
        let exportService = ControllableExportService()
        let viewModel = makeInjectedEditorViewModel(harness, exportService: exportService)
        await viewModel.load()
        let first = CompletionFlag()
        let second = CompletionFlag()
        let third = CompletionFlag()
        let drainedURL = URL(fileURLWithPath: "/tmp/Drained.mp4")

        let firstRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/First.mp4"), includeCaptions: false)
            first.isComplete = true
        }
        #expect(await waitUntil { exportService.startedExports == 1 })
        viewModel.cancelActiveExport()

        let secondRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/Second.mp4"), includeCaptions: false)
            second.isComplete = true
        }
        let thirdRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/Third.mp4"), includeCaptions: false)
            third.isComplete = true
        }
        #expect(await waitUntil { viewModel.exportQueue.jobs.count == 3 })
        for _ in 0..<50 { await Task.yield() }

        exportService.finishNextExport(with: URL(fileURLWithPath: "/tmp/First.mp4"))

        var attempts = 0
        while !(second.isComplete && third.isComplete), attempts < 2000 {
            if exportService.hasPendingExport {
                exportService.finishNextExport(with: drainedURL)
            }
            await Task.yield()
            attempts += 1
        }

        #expect(second.isComplete)
        #expect(third.isComplete)
        #expect(!viewModel.exportQueue.hasActiveJob)
        if first.isComplete && second.isComplete && third.isComplete {
            await firstRun.value
            await secondRun.value
            await thirdRun.value
        }
        viewModel.tearDown()
    }

    @Test func exportQueuePersistFailureIsSurfaced() async {
        let harness = TestHarness()
        harness.exportHistoryRepository.saveError = EditorLifecycleFailure()
        let viewModel = await makeLoadedViewModel(harness)

        await viewModel.clearFinishedExports()

        #expect(viewModel.errorMessage == "Lifecycle failure")
        viewModel.tearDown()
    }
}
