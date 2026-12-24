import AppKit
import AVFoundation
import Foundation
import Testing
@testable import EditReady

@MainActor
final class StubMediaLibrary: MediaLibraryRepository {
    var assets: [MediaAsset] = []
    var importError: Error?
    var importedKind: MediaKind = .video

    @MainActor
    func importMedia(from url: URL) async throws -> MediaAsset {
        if let importError { throw importError }
        let asset = MediaAsset(
            name: url.deletingPathExtension().lastPathComponent,
            duration: 5,
            kind: importedKind
        )
        assets.append(asset)
        return asset
    }

    @MainActor
    func loadMedia() async throws -> [MediaAsset] {
        assets
    }

    @MainActor
    func url(for assetID: UUID) async throws -> URL {
        URL(fileURLWithPath: "/tmp/clip.mov")
    }

    @MainActor
    func delete(assetID: UUID) async throws {
        assets.removeAll { $0.id == assetID }
    }
}

@MainActor
final class StubTranscriptRepository: TranscriptRepository {
    var transcripts: [UUID: [TranscriptWord]] = [:]
    var loadError: Error?
    var saveError: Error?

    @MainActor
    func loadTranscripts() async throws -> [UUID: [TranscriptWord]] {
        if let loadError { throw loadError }
        return transcripts
    }

    @MainActor
    func save(_ words: [TranscriptWord], for assetID: UUID) async throws {
        if let saveError { throw saveError }
        transcripts[assetID] = words
    }

    @MainActor
    func deleteTranscript(for assetID: UUID) async throws {
        transcripts[assetID] = nil
    }
}

@MainActor
final class StubTimelineRepository: TimelineRepository {
    var timelines: [Timeline] = [.empty]
    var activeTimelineID: UUID?
    var saveCount = 0
    var saveError: Error?

    var timeline: Timeline {
        get { timelines.first ?? .empty }
        set { timelines = [newValue] }
    }

    @MainActor
    func loadTimelines() async throws -> [Timeline] {
        timelines
    }

    @MainActor
    func saveTimelines(_ timelines: [Timeline]) async throws {
        if let saveError { throw saveError }
        self.timelines = timelines
        saveCount += 1
    }

    @MainActor
    func saveActiveTimelineID(_ id: UUID) async throws {
        if let saveError { throw saveError }
        activeTimelineID = id
    }

    @MainActor
    func loadActiveTimelineID() async throws -> UUID? {
        activeTimelineID
    }
}

@MainActor
final class StubProjectSettingsRepository: ProjectSettingsRepository {
    var projectName: String?
    var lastSpeechScript: String?
    var canvasSize: CanvasSize?
    var captionStyles: CaptionStyleSettings?
    var exportRangeMarkers: ExportRangeMarkers?
    var activeTimelineID: UUID?
    var loadError: Error?
    var saveError: Error?

    @MainActor
    func loadProjectName() async throws -> String? {
        if let loadError { throw loadError }
        return projectName
    }

    @MainActor
    func saveProjectName(_ name: String) async throws {
        if let saveError { throw saveError }
        projectName = name
    }

    @MainActor
    func loadLastSpeechScript() async throws -> String? {
        lastSpeechScript
    }

    @MainActor
    func saveLastSpeechScript(_ script: String) async throws {
        if let saveError { throw saveError }
        lastSpeechScript = script
    }

    @MainActor
    func loadCanvasSize() async throws -> CanvasSize? {
        canvasSize
    }

    @MainActor
    func loadCaptionStyles() async throws -> CaptionStyleSettings? {
        captionStyles
    }

    @MainActor
    func saveCaptionStyles(_ settings: CaptionStyleSettings) async throws {
        if let saveError { throw saveError }
        captionStyles = settings
    }

    @MainActor
    func saveCanvasSize(_ size: CanvasSize) async throws {
        if let saveError { throw saveError }
        canvasSize = size
    }

    @MainActor
    func loadExportRangeMarkers() async throws -> ExportRangeMarkers? {
        if let loadError { throw loadError }
        return exportRangeMarkers
    }

    @MainActor
    func saveExportRangeMarkers(_ markers: ExportRangeMarkers) async throws {
        if let saveError { throw saveError }
        exportRangeMarkers = markers
    }

    @MainActor
    func loadActiveTimelineID() async throws -> UUID? {
        activeTimelineID
    }

    @MainActor
    func saveActiveTimelineID(_ id: UUID) async throws {
        if let saveError { throw saveError }
        activeTimelineID = id
    }
}

@MainActor
final class StubPlaybackService: TimelinePlaybackService {
    var error: Error?
    var requestedCanvases: [CanvasSize] = []

    @MainActor
    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize) async throws -> AVPlayerItem {
        if let error { throw error }
        requestedCanvases.append(canvas)
        return AVPlayerItem(asset: AVMutableComposition())
    }
}

@MainActor
final class StubExportService: TimelineExportService {
    var exportedURLs: [URL] = []
    var exportedCaptionCounts: [Int] = []
    var exportedRanges: [TimeRange?] = []
    var exportedTargets: [ExportTarget] = []
    var exportedCanvases: [CanvasSize] = []
    var exportedCaptionStyles: [CaptionStyleSettings] = []
    var error: Error?
    var holdUntilCancelled = false
    private(set) var maxConcurrentExports = 0
    private var concurrentExports = 0

    @MainActor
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
        concurrentExports += 1
        maxConcurrentExports = max(maxConcurrentExports, concurrentExports)
        defer { concurrentExports -= 1 }
        exportedCaptionStyles.append(captionStyles)
        progressHandler?(0.5)
        progressHandler?(1)
        if holdUntilCancelled {
            while !Task.isCancelled {
                await Task.yield()
            }
            throw CancellationError()
        }
        if let error { throw error }
        exportedURLs.append(url)
        exportedCaptionCounts.append(captions.count)
        exportedRanges.append(range)
        exportedTargets.append(target)
        exportedCanvases.append(canvas)
        return url
    }
}

@MainActor
final class StubThumbnailService: MediaThumbnailService {
    var image: NSImage?
    var error: Error?

    @MainActor
    func thumbnail(for assetID: UUID) async throws -> NSImage? {
        if let error { throw error }
        return image
    }
}

@MainActor
final class StubWaveformService: WaveformService {
    var peaks: [Float] = []
    var requestedAssetIDs: [UUID] = []
    var error: Error?

    @MainActor
    func peaks(for assetID: UUID, bucketCount: Int) async throws -> [Float] {
        if let error { throw error }
        requestedAssetIDs.append(assetID)
        return peaks
    }
}

@MainActor
final class StubTranscriptionService: TranscriptionService {
    var words: [TranscriptWord] = []
    var error: Error?

    @MainActor
    func transcribe(assetID: UUID) async throws -> [TranscriptWord] {
        if let error { throw error }
        return words
    }
}

@MainActor
final class StubDocumentExportService: DocumentExportService {
    var writtenTexts: [String] = []
    var writtenURLs: [URL] = []
    var error: Error?

    @MainActor
    func write(_ text: String, to url: URL) async throws {
        if let error { throw error }
        writtenTexts.append(text)
        writtenURLs.append(url)
    }
}

final class StubGenerationConfigurationStore: GenerationConfigurationStore {
    var configuration = GenerationConfiguration.empty
    var savedAPIKeys: [String?] = []
    var savedEndpoints: [String] = []
    var savedServiceNames: [String] = []
    var savedModelIDs: [(modelID: String, capability: GenerationCapability)] = []
    var loadError: Error?
    var saveError: Error?

    func load() throws -> GenerationConfiguration {
        if let loadError { throw loadError }
        return configuration
    }

    func saveAPIKey(_ apiKey: String?) throws {
        if let saveError { throw saveError }
        savedAPIKeys.append(apiKey)
        configuration.apiKey = apiKey
    }

    func saveEndpoint(_ endpointURL: String) throws {
        if let saveError { throw saveError }
        savedEndpoints.append(endpointURL)
        configuration.baseURL = endpointURL
    }

    func saveServiceName(_ serviceName: String) throws {
        if let saveError { throw saveError }
        savedServiceNames.append(serviceName)
        configuration.serviceName = serviceName
    }

    func saveModelID(_ modelID: String, for capability: GenerationCapability) throws {
        if let saveError { throw saveError }
        savedModelIDs.append((modelID, capability))
        configuration.modelIDs[capability] = modelID
    }
}

final class StubGenerationProviderFactory: GenerationProviderFactory {
    var registry = GenerationProviderRegistry()
    var receivedConfigurations: [GenerationConfiguration] = []

    func makeRegistry(configuration: GenerationConfiguration) -> GenerationProviderRegistry {
        receivedConfigurations.append(configuration)
        return registry
    }
}

final class StubSceneDetectionService: SceneDetectionService {
    var cuts: [Double] = []
    var error: Error?

    func detectSceneCuts(in assetID: UUID) async throws -> [Double] {
        if let error { throw error }
        return cuts
    }
}

final class StubFrameColorStatisticsProvider: FrameColorStatisticsProviding {
    var statisticsByAssetID: [UUID: ColorStatistics] = [:]
    var defaultStatistics = ColorStatistics(meanRed: 0.5, meanGreen: 0.5, meanBlue: 0.5)
    var error: Error?

    func statistics(for assetID: UUID, at seconds: Double) async throws -> ColorStatistics {
        if let error { throw error }
        return statisticsByAssetID[assetID] ?? defaultStatistics
    }
}

final class StubStillImageMaterializer: StillImageMaterializer {
    var materializedURL = URL(fileURLWithPath: "/tmp/materialized-still.mov")
    var materializedImageURLs: [URL] = []
    var materializedDurations: [Double] = []
    var error: Error?

    func materialize(imageURL: URL, duration: Double) async throws -> URL {
        if let error { throw error }
        materializedImageURLs.append(imageURL)
        materializedDurations.append(duration)
        return materializedURL
    }
}

private struct TestFailure: LocalizedError {
    var errorDescription: String? { "Test failure" }
}

@MainActor
struct TestHarness {
    let mediaLibrary = StubMediaLibrary()
    let timelineRepository = StubTimelineRepository()
    let timelineVersionRepository = StubTimelineVersionRepository()
    let settingsRepository = StubProjectSettingsRepository()
    let shortcutSettingsRepository = StubShortcutSettingsRepository()
    let exportHistoryRepository = StubExportHistoryRepository()
    let transcriptRepository = StubTranscriptRepository()
    let playbackService = StubPlaybackService()
    let exportService = StubExportService()
    let motionGraphicsExportService = StubMotionGraphicsExportService()
    let transcriptionService = StubTranscriptionService()
    let documentExportService = StubDocumentExportService()
    let thumbnailService = StubThumbnailService()
    let waveformService = StubWaveformService()
    let generationConfigurationStore = StubGenerationConfigurationStore()
    let generationProviderFactory = StubGenerationProviderFactory()
    let generationApprovalRepository = StubGenerationApprovalRepository()
    let stillImageMaterializer = StubStillImageMaterializer()
    let sceneDetectionService = StubSceneDetectionService()
    let frameColorStatisticsProvider = StubFrameColorStatisticsProvider()

    func makeViewModel() -> EditorViewModel {
        EditorViewModel(
            importMediaUseCase: ImportMediaUseCase(mediaLibrary: mediaLibrary),
            loadProjectUseCase: LoadProjectUseCase(
                mediaLibrary: mediaLibrary,
                timelineRepository: timelineRepository,
                settingsRepository: settingsRepository
            ),
            saveTimelineUseCase: SaveTimelineUseCase(timelineRepository: timelineRepository),
            removeMediaUseCase: RemoveMediaUseCase(mediaLibrary: mediaLibrary),
            resolveMediaURLUseCase: ResolveMediaURLUseCase(mediaLibrary: mediaLibrary),
            renameProjectUseCase: RenameProjectUseCase(settingsRepository: settingsRepository),
            saveCanvasUseCase: SaveCanvasUseCase(settingsRepository: settingsRepository),
            saveCaptionStylesUseCase: SaveCaptionStylesUseCase(settingsRepository: settingsRepository),
            projectSettingsRepository: settingsRepository,
            loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase(repository: shortcutSettingsRepository),
            saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase(repository: shortcutSettingsRepository),
            timelineVersionRepository: timelineVersionRepository,
            exportHistoryRepository: exportHistoryRepository,
            transcriptRepository: transcriptRepository,
            playbackService: playbackService,
            exportService: exportService,
            motionGraphicsExportService: motionGraphicsExportService,
            transcriptionService: transcriptionService,
            documentExportService: documentExportService,
            thumbnailService: thumbnailService,
            waveformService: waveformService,
            generationConfigurationStore: generationConfigurationStore,
            generationProviderFactory: generationProviderFactory,
            generationApprovalRepository: generationApprovalRepository,
            stillImageMaterializer: stillImageMaterializer,
            sceneDetectionService: sceneDetectionService,
            frameColorStatisticsProvider: frameColorStatisticsProvider,
            loadSpeechScriptUseCase: LoadSpeechScriptUseCase(settingsRepository: settingsRepository),
            saveSpeechScriptUseCase: SaveSpeechScriptUseCase(settingsRepository: settingsRepository)
        )
    }
}

@Suite("EditorViewModel")
@MainActor
struct EditorViewModelTests {
    @Test func loadPopulatesMediaAndTimeline() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "A", duration: 2, kind: .video)]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.assets.count == 1)
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func startupLoadsOtherConcernsAfterProjectFailure() async {
        let harness = TestHarness()
        harness.settingsRepository.loadError = TestFailure()
        harness.shortcutSettingsRepository.settings = ShortcutSettings()
        harness.timelineVersionRepository.versions = [
            TimelineVersion(kind: .automatic, timeline: .empty)
        ]
        harness.exportHistoryRepository.jobs = [
            ExportJob(
                destinationURL: URL(fileURLWithPath: "/tmp/kept.mp4"),
                includeCaptions: false,
                targetMegabytes: 0,
                range: nil,
                canvas: .defaultCanvas,
                captionStyles: CaptionStyleSettings()
            )
        ]
        let viewModel = harness.makeViewModel()

        await viewModel.load()

        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.versions.count == 1)
        #expect(viewModel.exportQueue.jobs.count == 1)
        #expect(harness.shortcutSettingsRepository.settings != nil)
        viewModel.tearDown()
    }

    @Test func newProjectClearsTimelineAndTranscripts() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))]
        )
        harness.transcriptRepository.transcripts = [
            asset.id: [TranscriptWord(text: "one", sourceRange: TimeRange(start: 0, duration: 1))]
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.newProject()

        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.transcripts.isEmpty)
        #expect(viewModel.projectName == RenameProjectUseCase.defaultName)
        #expect(harness.timelineRepository.timeline.isEmpty)
        viewModel.tearDown()
    }

    @Test func playOnEmptyTimelineDoesNothing() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        viewModel.togglePlayback()

        #expect(!viewModel.isPlaying)
        #expect(viewModel.player.rate == 0)
        viewModel.tearDown()
    }

    @Test func removingMediaUsedByAVersionIsRefused() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 5, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineVersionRepository.versions = [
            TimelineVersion(
                kind: .automatic,
                timeline: Timeline(
                    clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 1))]
                )
            )
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.removeAsset(asset)

        #expect(harness.mediaLibrary.assets.count == 1)
        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func missingMediaReferenceFailsPreviewGracefully() async {
        let harness = TestHarness()
        harness.playbackService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.refreshPreview()

        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func removingMediaClearsCachedWaveform() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.waveforms[audio.id] != nil)

        await viewModel.removeAsset(audio)

        #expect(viewModel.waveforms[audio.id] == nil)
        viewModel.tearDown()
    }

    @Test func loadUsesStoredProjectName() async {
        let harness = TestHarness()
        harness.settingsRepository.projectName = "Saved Project"
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.projectName == "Saved Project")
        viewModel.tearDown()
    }

    @Test func loadFallsBackToDefaultProjectName() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.projectName == RenameProjectUseCase.defaultName)
        viewModel.tearDown()
    }

    @Test func renameProjectTrimsAndPersists() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.renameProject(to: "  My Film  ")
        #expect(viewModel.projectName == "My Film")
        #expect(harness.settingsRepository.projectName == "My Film")
        viewModel.tearDown()
    }

    @Test func renameProjectRejectsEmptyName() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.renameProject(to: "   ")
        #expect(viewModel.errorMessage == "Project name cannot be empty.")
        #expect(harness.settingsRepository.projectName == nil)
        viewModel.tearDown()
    }

    @Test func renameProjectFailureShowsError() async {
        let harness = TestHarness()
        harness.settingsRepository.saveError = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.renameProject(to: "My Film")
        #expect(viewModel.errorMessage == "Test failure")
        #expect(viewModel.projectName == RenameProjectUseCase.defaultName)
        viewModel.tearDown()
    }

    @Test func addAssetAppendsClipAndPersists() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 4, kind: .video))
        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.duration == 4)
        #expect(harness.timelineRepository.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func splitAtPlayheadSplitsClip() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 4, kind: .video))
        viewModel.seek(to: 2)
        #expect(viewModel.canSplitAtPlayhead)
        await viewModel.splitAtPlayhead()
        #expect(viewModel.timeline.clips.count == 2)
        viewModel.tearDown()
    }

    @Test func deleteSelectedClipRemovesIt() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        viewModel.selectedClipID = viewModel.timeline.clips[0].id
        await viewModel.deleteSelectedClip()
        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.selectedClipID == nil)
        viewModel.tearDown()
    }

    @Test func selectAllAndToggleClipSelection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let asset = MediaAsset(name: "A", duration: 5, kind: .video)
        await viewModel.addAssetToTimeline(asset)
        await viewModel.addAssetToTimeline(asset)
        #expect(viewModel.timeline.clips.count == 2)

        viewModel.selectAllClips()
        #expect(viewModel.selectedClipIDs.count == 2)
        #expect(viewModel.selectedClipID == nil)

        let firstID = viewModel.timeline.clips[0].id
        viewModel.toggleClipSelection(id: firstID)
        #expect(viewModel.selectedClipIDs == [viewModel.timeline.clips[1].id])

        await viewModel.deleteSelectedClip()
        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.selectedClipIDs.isEmpty)

        await viewModel.undo()
        #expect(viewModel.timeline.clips.count == 2)
        viewModel.tearDown()
    }

    @Test func deletingMultipleSelectedClipsKeepsOneHistoryEntry() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let asset = MediaAsset(name: "A", duration: 3, kind: .video)
        await viewModel.addAssetToTimeline(asset)
        await viewModel.addAssetToTimeline(asset)
        await viewModel.addAssetToTimeline(asset)
        viewModel.selectAllClips()

        await viewModel.deleteSelectedClip()

        #expect(viewModel.timeline.isEmpty)
        await viewModel.undo()
        #expect(viewModel.timeline.clips.count == 3)
        viewModel.tearDown()
    }

    @Test func moveSelectedClipReordersTimeline() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let first = MediaAsset(name: "A", duration: 1, kind: .video)
        let second = MediaAsset(name: "B", duration: 2, kind: .video)
        await viewModel.addAssetToTimeline(first)
        await viewModel.addAssetToTimeline(second)
        viewModel.selectedClipID = viewModel.timeline.clips[1].id
        #expect(viewModel.canMoveSelectedClip(offset: -1))
        await viewModel.moveSelectedClip(offset: -1)
        #expect(viewModel.timeline.clips[0].assetID == second.id)
        viewModel.tearDown()
    }

    @Test func trimUpdatesInMemoryThenCommits() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        let clipID = viewModel.timeline.clips[0].id
        viewModel.trimClip(id: clipID, edge: .trailing, by: -1)
        #expect(viewModel.timeline.duration == 3)
        await viewModel.commitTrim()
        #expect(harness.timelineRepository.timeline.duration == 3)
        viewModel.tearDown()
    }

    @Test func seekClampsToTimelineBounds() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        viewModel.seek(to: 99)
        #expect(viewModel.playheadSeconds == 2)
        viewModel.seek(to: -5)
        #expect(viewModel.playheadSeconds == 0)
        viewModel.tearDown()
    }

    @Test func importMediaAddsAssets() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.importMedia(from: [URL(fileURLWithPath: "/tmp/a.mov")])
        #expect(viewModel.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func importFailureShowsError() async {
        let harness = TestHarness()
        harness.mediaLibrary.importError = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.importMedia(from: [URL(fileURLWithPath: "/tmp/a.mov")])
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.clearError()
        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func exportSuccessUpdatesState() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        let url = URL(fileURLWithPath: "/tmp/out.mp4")
        await viewModel.exportVideo(to: url)
        #expect(viewModel.exportState == .finished(url))
        #expect(harness.exportService.exportedURLs == [url])
        viewModel.tearDown()
    }

    @Test func exportFailureShowsError() async {
        let harness = TestHarness()
        harness.exportService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))
        #expect(viewModel.exportState == .failed("Test failure"))
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func exportEmptyTimelineShowsError() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.exportVideo(to: URL(fileURLWithPath: "/tmp/out.mp4"))
        #expect(viewModel.exportState == .idle)
        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func saveFailureShowsError() async {
        let harness = TestHarness()
        harness.timelineRepository.saveError = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func previewFailureShowsError() async {
        let harness = TestHarness()
        harness.playbackService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func moveSelectionReportsBounds() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(!viewModel.canMoveSelectedClip(offset: 1))
        #expect(!viewModel.canMoveClip(id: UUID(), offset: 0))
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 1, kind: .video))
        viewModel.selectedClipID = viewModel.timeline.clips[0].id
        #expect(!viewModel.canMoveSelectedClip(offset: 1))
        #expect(!viewModel.canMoveSelectedClip(offset: -1))
        viewModel.tearDown()
    }

    @Test func trimIgnoresUnknownAsset() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        let clipID = viewModel.timeline.clips[0].id
        viewModel.trimClip(id: clipID, edge: .trailing, by: -1)
        #expect(viewModel.timeline.duration == 2)
        viewModel.tearDown()
    }

    @Test func deletingAnotherClipKeepsSelection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 1, kind: .video))
        await viewModel.addAssetToTimeline(MediaAsset(name: "B", duration: 1, kind: .video))
        let firstClipID = viewModel.timeline.clips[0].id
        let secondClipID = viewModel.timeline.clips[1].id
        viewModel.selectedClipID = firstClipID
        await viewModel.deleteClip(id: secondClipID)
        #expect(viewModel.selectedClipID == firstClipID)
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func undoAndRedoRestoreTimeline() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        #expect(viewModel.canUndo)
        await viewModel.undo()
        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.canRedo)
        await viewModel.redo()
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func deletingWordCutsTimeline() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 2, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        let wordID = viewModel.transcriptWords[0].id
        await viewModel.deleteWord(assetID: asset.id, wordID: wordID)
        #expect(viewModel.timeline.duration == 9)
        #expect(viewModel.timeline.clips.count == 2)
        #expect(viewModel.transcriptWords.isEmpty)
        viewModel.tearDown()
    }

    @Test func cleaningFillersCutsEveryFiller() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 3, duration: 1)),
            TranscriptWord(text: "uh", sourceRange: TimeRange(start: 5, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        await viewModel.removeFillerWords(assetID: asset.id)
        #expect(viewModel.timeline.duration == 8)
        #expect(viewModel.transcriptWords.map(\.text) == ["hello"])
        viewModel.tearDown()
    }

    @Test func transcriptionFailureShowsError() async {
        let harness = TestHarness()
        harness.transcriptionService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(MediaAsset(name: "A", duration: 2, kind: .video))
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func captionsFollowPlayhead() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        viewModel.toggleCaptions()
        viewModel.seek(to: 1.5)
        #expect(viewModel.currentCaption == "hello")
        viewModel.seek(to: 5)
        #expect(viewModel.currentCaption == nil)
        viewModel.toggleCaptions()
        #expect(viewModel.currentCaption == nil)
        viewModel.tearDown()
    }

    @Test func exportCaptionsWritesSRT() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        let url = URL(fileURLWithPath: "/tmp/captions.srt")
        await viewModel.exportCaptions(to: url)
        #expect(harness.documentExportService.writtenURLs == [url])
        #expect(harness.documentExportService.writtenTexts.first?.contains("-->") == true)
        viewModel.tearDown()
    }

    @Test func exportCaptionsWithoutTranscriptShowsError() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.exportCaptions(to: URL(fileURLWithPath: "/tmp/captions.srt"))
        #expect(viewModel.errorMessage != nil)
        #expect(harness.documentExportService.writtenTexts.isEmpty)
        viewModel.tearDown()
    }

    @Test func exportEDLWritesEvents() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Take A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        let url = URL(fileURLWithPath: "/tmp/edit.edl")
        await viewModel.exportEDL(to: url)
        let written = harness.documentExportService.writtenTexts.first ?? ""
        #expect(written.contains("TITLE: EditReady Export"))
        #expect(written.contains("FROM CLIP NAME: Take A"))
        #expect(written.contains("00:00:02:00"))
        viewModel.tearDown()
    }

    @Test func removeAssetBlocksWhileUsedOnTimeline() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.removeAsset(asset)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func removeAssetDeletesUnusedMedia() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.removeAsset(asset)
        #expect(viewModel.assets.isEmpty)
        #expect(harness.mediaLibrary.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func selectingAssetUpdatesSelectionAndTranscriptTarget() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hi", sourceRange: TimeRange(start: 0, duration: 0.5))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        viewModel.selectAsset(asset)
        #expect(viewModel.selectedAssetID == asset.id)
        #expect(viewModel.transcriptAssetID == asset.id)
        viewModel.tearDown()
    }

    @Test func transcribeSelectedAssetRequiresSelection() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribeSelectedAsset()
        #expect(viewModel.errorMessage == "Select a media item first.")
        viewModel.tearDown()
    }

    @Test func transcribeSelectedAssetTranscribesSelection() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hi", sourceRange: TimeRange(start: 0, duration: 0.5))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.selectAsset(asset)
        await viewModel.transcribeSelectedAsset()
        #expect(viewModel.transcriptWords.count == 1)
        viewModel.tearDown()
    }

    @Test func seekingToWordMovesPlayhead() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hi", sourceRange: TimeRange(start: 4, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        viewModel.seekToWord(viewModel.transcriptWords[0].id)
        #expect(viewModel.playheadSeconds == 4)
        viewModel.tearDown()
    }

    @Test func seekingToWordWithoutClipKeepsPlayhead() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.transcriptionService.words = [
            TranscriptWord(text: "hi", sourceRange: TimeRange(start: 4, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        viewModel.seekToWord(viewModel.transcriptWords[0].id)
        #expect(viewModel.playheadSeconds == 0)
        viewModel.tearDown()
    }

    @Test func transcriptWrappersTargetCurrentTranscript() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 1, duration: 1)),
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 3, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        await viewModel.deleteWord(viewModel.transcriptWords[0].id)
        #expect(viewModel.timeline.duration == 9)
        await viewModel.removeFillerWordsFromTranscript()
        #expect(viewModel.errorMessage == "No filler words found in this transcript.")
        viewModel.tearDown()
    }

    @Test func playbackControlsMovePlayhead() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 10, kind: .video))
        viewModel.togglePlayback()
        #expect(viewModel.isPlaying)
        viewModel.togglePlayback()
        #expect(!viewModel.isPlaying)
        viewModel.skip(by: 5)
        #expect(viewModel.playheadSeconds == 5)
        viewModel.skip(by: -2)
        #expect(viewModel.playheadSeconds == 3)
        viewModel.tearDown()
    }

    @Test func undoHistoryIsCapped() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        for _ in 0..<55 {
            await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 0.1, kind: .video))
        }
        for _ in 0..<55 {
            await viewModel.undo()
        }
        #expect(!viewModel.canUndo)
        #expect(viewModel.timeline.clips.count == 5)
        viewModel.tearDown()
    }

    @Test func addButtonRoutesAudioAssetToAudioTrack() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        let video = MediaAsset(name: "Shot", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [audio, video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.seek(to: 1)

        await viewModel.addAssetToTimeline(audio)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.audioTracks[0][0].timelineStart == 1)
        #expect(harness.timelineRepository.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }

    @Test func addAudioAssetPlacesClipAtPlayhead() async {        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Video", duration: 2, kind: .video))
        viewModel.seek(to: 1)
        await viewModel.addAudioAssetToTimeline(audio)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.audioTracks[0][0].timelineStart == 1)
        #expect(viewModel.selectedAudioClipID == viewModel.timeline.audioTracks[0][0].id)
        #expect(harness.timelineRepository.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }

    @Test func addAudioAssetReportsOccupiedTrack() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        viewModel.seek(to: 1)
        await viewModel.addAudioAssetToTimeline(audio)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }

    @Test func addAudioAssetUsesNextFreeTrack() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioTrack()
        await viewModel.addAudioAssetToTimeline(audio)
        viewModel.seek(to: 1)
        await viewModel.addAudioAssetToTimeline(audio)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.audioTracks[1].count == 1)
        viewModel.tearDown()
    }

    @Test func splitSelectedAudioAtPlayhead() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 4, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        viewModel.seek(to: 2)
        #expect(viewModel.canSplitAtPlayhead)
        await viewModel.splitAtPlayhead()
        #expect(viewModel.timeline.audioTracks[0].count == 2)
        #expect(viewModel.timeline.audioTracks[0][1].timelineStart == 2)
        viewModel.tearDown()
    }

    @Test func canSplitAtPlayheadUsesSelectedAudioClipGuards() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 4, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        viewModel.seek(to: 0.01)
        #expect(!viewModel.canSplitAtPlayhead)
        viewModel.seek(to: 2)
        #expect(viewModel.canSplitAtPlayhead)
        viewModel.tearDown()
    }

    @Test func moveAudioClipRejectsOverlap() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        let firstClipID = viewModel.timeline.audioTracks[0][0].id
        viewModel.seek(to: 5)
        await viewModel.addAudioAssetToTimeline(audio)
        #expect(!viewModel.canMoveAudioClip(id: firstClipID, toTimelineStart: 4))
        await viewModel.moveAudioClip(id: firstClipID, toTimelineStart: 4)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.timeline.audioTracks[0][0].timelineStart == 0)
        viewModel.tearDown()
    }

    @Test func trimAudioClipTrimsAndCommits() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 4, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        let clipID = viewModel.timeline.audioTracks[0][0].id
        viewModel.trimAudioClip(id: clipID, edge: .trailing, by: -1)
        #expect(viewModel.timeline.audioTracks[0][0].duration == 3)
        await viewModel.commitTrim()
        #expect(harness.timelineRepository.timeline.audioTracks[0][0].duration == 3)
        viewModel.tearDown()
    }

    @Test func audioAssetCountsAsInUse() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 2, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.removeAsset(audio)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.assets.count == 1)
        viewModel.tearDown()
    }

    @Test func removeAudioTrackRequiresEmptyTrack() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 2, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioTrack()
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.removeAudioTrack(at: 0)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.timeline.audioTracks.count == 2)
        viewModel.tearDown()
    }

    @Test func deletingAudioClipClearsSelection() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 2, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.deleteSelectedClip()
        #expect(viewModel.timeline.audioTracks[0].isEmpty)
        #expect(viewModel.selectedAudioClipID == nil)
        viewModel.tearDown()
    }

    @Test func undoRestoresDeletedAudioTrackClip() async {
        let harness = TestHarness()
        let audio = MediaAsset(name: "Music", duration: 2, kind: .audio)
        harness.mediaLibrary.assets = [audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.deleteSelectedClip()
        await viewModel.undo()
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }

    @Test func exportEDLOnEmptyTimelineShowsError() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.exportEDL(to: URL(fileURLWithPath: "/tmp/edit.edl"))
        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func exportCaptionsWriteFailureShowsError() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1))
        ]
        harness.documentExportService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        await viewModel.exportCaptions(to: URL(fileURLWithPath: "/tmp/captions.srt"))
        #expect(viewModel.errorMessage == "Test failure")
        viewModel.tearDown()
    }

    @Test func trimSelectedClipTrimsAndCommits() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        viewModel.selectedClipID = viewModel.timeline.clips[0].id
        await viewModel.trimSelectedClip(edge: .trailing, by: -1)
        #expect(viewModel.timeline.duration == 3)
        #expect(harness.timelineRepository.timeline.duration == 3)
        viewModel.tearDown()
    }

    @Test func captionsVisibilityCanBeSetExactly() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.setCaptionsVisible(true)
        #expect(viewModel.isShowingCaptions)
        viewModel.setCaptionsVisible(false)
        #expect(!viewModel.isShowingCaptions)
        viewModel.tearDown()
    }

    @Test func mediaURLResolvesThroughUseCase() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        let viewModel = harness.makeViewModel()
        let resolvedURL = await viewModel.mediaURL(for: asset)
        #expect(resolvedURL == URL(fileURLWithPath: "/tmp/clip.mov"))
        viewModel.tearDown()
    }

    @Test func thumbnailsLoadOnProjectLoad() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 2, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.thumbnailService.image = NSImage(size: NSSize(width: 10, height: 10))
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.thumbnails[asset.id] != nil)
        viewModel.tearDown()
    }

    @Test func waveformsLoadForAudioAssets() async {
        let harness = TestHarness()
        let audioAsset = MediaAsset(name: "Music", duration: 5, kind: .audio)
        harness.mediaLibrary.assets = [audioAsset]
        harness.waveformService.peaks = [0.1, 0.9, 0.4]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.waveforms[audioAsset.id] == [0.1, 0.9, 0.4])
        #expect(harness.waveformService.requestedAssetIDs == [audioAsset.id])
        let clip = TimelineClip(assetID: audioAsset.id, sourceRange: TimeRange(start: 0, duration: 1))
        #expect(viewModel.waveform(for: clip) == [0.1, 0.9, 0.4])
        viewModel.tearDown()
    }

    @Test func waveformsSkipAssetsWithoutTranscript() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Video", duration: 5, kind: .video)]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(harness.waveformService.requestedAssetIDs.isEmpty)
        viewModel.tearDown()
    }

    @Test func waveformFailureDoesNotSurfaceAlert() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Music", duration: 5, kind: .audio)]
        harness.waveformService.error = TestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        #expect(viewModel.waveforms.isEmpty)
        #expect(viewModel.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func waveformLoadsOnImport() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.waveformService.peaks = [0.5]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.importMedia(from: [URL(fileURLWithPath: "/tmp/music.wav")])
        #expect(viewModel.waveforms.count == 1)
        viewModel.tearDown()
    }

    @Test func exportWithCaptionsPassesCues() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "A", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 1, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(asset)
        await viewModel.transcribe(asset)
        await viewModel.exportVideoWithCaptions(to: URL(fileURLWithPath: "/tmp/edit.mp4"))
        #expect(harness.exportService.exportedCaptionCounts == [1])
        viewModel.tearDown()
    }

    @Test func cancellingExportResetsState() async {
        let harness = TestHarness()
        harness.exportService.holdUntilCancelled = true
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        viewModel.startExport(to: URL(fileURLWithPath: "/tmp/edit.mp4"), includeCaptions: false)
        for _ in 0..<10 {
            await Task.yield()
        }
        viewModel.cancelExport()
        for _ in 0..<10 {
            await Task.yield()
        }
        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }
}

@Suite("Editor mappers")
@MainActor
struct EditorMapperTests {
    @Test func mediaAssetModelMapsToDomain() {
        let model = MediaAssetModel(
            id: UUID(),
            name: "Clip",
            duration: 3,
            kind: MediaKind.audio.rawValue,
            frameRate: 24,
            bookmark: Data()
        )
        let asset = MediaAssetMapper.toDomain(model)
        #expect(asset.id == model.id)
        #expect(asset.name == "Clip")
        #expect(asset.kind == .audio)
        #expect(asset.frameRate == 24)
    }

    @Test func timelineClipRoundTrips() {
        let clip = TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2))
        let model = TimelineClipMapper.toModel(clip, orderIndex: 3)
        #expect(model.orderIndex == 3)
        #expect(TimelineClipMapper.toDomain(model) == clip)
    }

    @Test func projectSettingsModelMapsName() {
        let model = ProjectSettingsModel(identifier: "project-settings", projectName: "My Film")
        #expect(ProjectSettingsMapper.toDomain(model) == "My Film")
    }

    @Test func timelineAudioClipRoundTrips() {
        let clip = TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0.5, duration: 2),
            timelineStart: 3
        )
        let model = TimelineAudioClipMapper.toModel(clip, trackIndex: 2, orderIndex: 4)
        #expect(model.trackIndex == 2)
        #expect(model.orderIndex == 4)
        #expect(TimelineAudioClipMapper.toDomain(model) == clip)
    }
}

@Suite("Project naming")
@MainActor
struct ProjectNamingTests {
    @Test func renameTrimsWhitespace() async throws {
        let settings = StubProjectSettingsRepository()
        let useCase = RenameProjectUseCase(settingsRepository: settings)
        let name = try await useCase.execute("  My Film \n")
        #expect(name == "My Film")
        #expect(settings.projectName == "My Film")
    }

    @Test func renameRejectsEmptyName() async {
        let settings = StubProjectSettingsRepository()
        let useCase = RenameProjectUseCase(settingsRepository: settings)
        await #expect(throws: ProjectNameError.empty) {
            _ = try await useCase.execute(" \n ")
        }
        #expect(settings.projectName == nil)
    }

    @Test func renameTruncatesToMaximumLength() async throws {
        let settings = StubProjectSettingsRepository()
        let useCase = RenameProjectUseCase(settingsRepository: settings)
        let longName = String(repeating: "a", count: 200)
        let name = try await useCase.execute(longName)
        #expect(name.count == RenameProjectUseCase.maximumLength)
    }

    @Test func renamePropagatesRepositoryFailure() async {
        let settings = StubProjectSettingsRepository()
        settings.saveError = TestFailure()
        let useCase = RenameProjectUseCase(settingsRepository: settings)
        await #expect(throws: TestFailure.self) {
            _ = try await useCase.execute("My Film")
        }
    }
}
