import AppKit
import AVFoundation
import Foundation
import Observation
import OSLog

nonisolated enum TranscriptCleanupTarget: Equatable {
    case asset(UUID)
    case unavailable(String)
}

@Observable
final class EditorViewModel {
     var assets: [MediaAsset] = []
     var timelines: [Timeline] = []
     var activeTimelineID: UUID = UUID()
    var timeline: Timeline {
        get {
            timelines.first { $0.id == activeTimelineID } ?? Timeline(id: activeTimelineID)
        }
        set {
            let previousTimelineID = activeTimelineID
            activeTimelineID = newValue.id
            captionCuesCache = nil
            if let index = timelines.firstIndex(where: { $0.id == previousTimelineID }) {
                timelines[index] = newValue
            } else if let index = timelines.firstIndex(where: { $0.id == newValue.id }) {
                timelines[index] = newValue
            } else {
                timelines.append(newValue)
            }
        }
    }
     private var captionCuesCache: [CaptionCue]?
     var projectName = RenameProjectUseCase.defaultName
     var canvas: CanvasSize = .defaultCanvas
     var captionStyleSettings = CaptionStyleSettings()
     var shortcutSettings: ShortcutSettings = .default
     var shortcutConflicts: [ShortcutConflict] = []
    var shortcutValidationMessage: String?
     var player = AVPlayer()
     var playheadSeconds: Double = 0
     var isPlaying = false
     var exportState: ExportState = .idle
     var exportQueue = ExportQueue()
     var errorMessage: String?
     var noticeMessage: String?
     var transcripts: [UUID: [TranscriptWord]] = [:] {
        didSet { captionCuesCache = nil }
     }
     var transcriptAssetID: UUID?
     var isTranscribing = false
     var isShowingCaptions = false
     var thumbnails: [UUID: NSImage] = [:]
     var waveforms: [UUID: [Float]] = [:]
     var versions: [TimelineVersion] = []
    var selectedClipIDs: Set<UUID> = []
    var selectedClipID: UUID? {
        get { selectedClipIDs.count == 1 ? selectedClipIDs.first : nil }
        set { selectedClipIDs = newValue.map { [$0] } ?? [] }
    }
    var agentEditedClipID: UUID?
    var agentEditClearTask: Task<Void, Never>?
    var pendingPreviewClipIDs: Set<UUID> = []
    var selectedAudioClipID: UUID?
    var selectedOverlayClipIDs: Set<UUID> = []
    var selectedTitleID: UUID?
    var selectedAssetID: UUID?
    let generation = GenerationPanelState()
    let exportRange = ExportRangeState()
    var pendingFCPXMLImportURL: URL?
    var isConfirmingFCPXMLImport = false
    var pendingSpeechCleanupPlan: SpeechCleanupPlan?
    var exportTargetMegabytes: Double = 0
    var generationProviders = GenerationProviderRegistry()
    var generationTask: Task<Void, Never>?

    let importMediaUseCase: ImportMediaUseCase
    let loadProjectUseCase: LoadProjectUseCase
    let saveTimelineUseCase: SaveTimelineUseCase
    let removeMediaUseCase: RemoveMediaUseCase
    let resolveMediaURLUseCase: ResolveMediaURLUseCase
    let renameProjectUseCase: RenameProjectUseCase
    let saveCanvasUseCase: SaveCanvasUseCase
    let saveCaptionStylesUseCase: SaveCaptionStylesUseCase
    let projectSettingsRepository: any ProjectSettingsRepository
    let loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase
    let saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase
    let timelineVersionRepository: any TimelineVersionRepository
    let exportHistoryRepository: any ExportHistoryRepository
    let transcriptRepository: any TranscriptRepository
    let playbackService: any TimelinePlaybackService
    let exportService: any TimelineExportService
    let motionGraphicsExportService: any MotionGraphicsExportService
    let transcriptionService: any TranscriptionService
    let documentExportService: any DocumentExportService
    let thumbnailService: any MediaThumbnailService
    let waveformService: any WaveformService
    let generationConfigurationStore: any GenerationConfigurationStore
    let generationProviderFactory: any GenerationProviderFactory
    let generationApprovalRepository: any GenerationApprovalRepository
    let stillImageMaterializer: any StillImageMaterializer
    let sceneDetectionService: any SceneDetectionService
    let frameColorStatisticsProvider: any FrameColorStatisticsProviding
    let loadSpeechScriptUseCase: LoadSpeechScriptUseCase
    let saveSpeechScriptUseCase: SaveSpeechScriptUseCase

    var timeObserver: Any?
    var previewTask: Task<Void, Never>?
    var exportTask: Task<Void, Never>?
    var exportQueueTask: Task<Void, Never>?
    var exportQueueRunID: UUID?
    var exportStateResetTask: Task<Void, Never>?
    var noticeResetTask: Task<Void, Never>?
    var exportFinishedResetDelay: Duration = .seconds(8)
    var history = TimelineHistory()
    var lastAutomaticSnapshot: Timeline?
    var isTrimming = false
    var isAdjustingColor = false
    var isAdjustingDucking = false
    var selectedClipScope: ColorStatistics?
    var isAdjustingSpeed = false
    var colorPreviewTask: Task<Void, Never>?
    static let waveformBucketCount = 240

    init(
        importMediaUseCase: ImportMediaUseCase,
        loadProjectUseCase: LoadProjectUseCase,
        saveTimelineUseCase: SaveTimelineUseCase,
        removeMediaUseCase: RemoveMediaUseCase,
        resolveMediaURLUseCase: ResolveMediaURLUseCase,
        renameProjectUseCase: RenameProjectUseCase,
        saveCanvasUseCase: SaveCanvasUseCase,
        saveCaptionStylesUseCase: SaveCaptionStylesUseCase,
        projectSettingsRepository: any ProjectSettingsRepository,
        loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase,
        saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase,
        timelineVersionRepository: any TimelineVersionRepository,
        exportHistoryRepository: any ExportHistoryRepository,
        transcriptRepository: any TranscriptRepository,
        playbackService: any TimelinePlaybackService,
        exportService: any TimelineExportService,
        motionGraphicsExportService: any MotionGraphicsExportService,
        transcriptionService: any TranscriptionService,
        documentExportService: any DocumentExportService,
        thumbnailService: any MediaThumbnailService,
        waveformService: any WaveformService,
        generationConfigurationStore: any GenerationConfigurationStore,
        generationProviderFactory: any GenerationProviderFactory,
        generationApprovalRepository: any GenerationApprovalRepository,
        stillImageMaterializer: any StillImageMaterializer,
        sceneDetectionService: any SceneDetectionService,
        frameColorStatisticsProvider: any FrameColorStatisticsProviding,
        loadSpeechScriptUseCase: LoadSpeechScriptUseCase,
        saveSpeechScriptUseCase: SaveSpeechScriptUseCase
    ) {
        self.importMediaUseCase = importMediaUseCase
        self.loadProjectUseCase = loadProjectUseCase
        self.saveTimelineUseCase = saveTimelineUseCase
        self.removeMediaUseCase = removeMediaUseCase
        self.resolveMediaURLUseCase = resolveMediaURLUseCase
        self.renameProjectUseCase = renameProjectUseCase
        self.saveCanvasUseCase = saveCanvasUseCase
        self.saveCaptionStylesUseCase = saveCaptionStylesUseCase
        self.projectSettingsRepository = projectSettingsRepository
        self.loadShortcutSettingsUseCase = loadShortcutSettingsUseCase
        self.saveShortcutSettingsUseCase = saveShortcutSettingsUseCase
        self.timelineVersionRepository = timelineVersionRepository
        self.exportHistoryRepository = exportHistoryRepository
        self.transcriptRepository = transcriptRepository
        self.playbackService = playbackService
        self.exportService = exportService
        self.motionGraphicsExportService = motionGraphicsExportService
        self.transcriptionService = transcriptionService
        self.documentExportService = documentExportService
        self.thumbnailService = thumbnailService
        self.waveformService = waveformService
        self.generationConfigurationStore = generationConfigurationStore
        self.generationProviderFactory = generationProviderFactory
        self.generationApprovalRepository = generationApprovalRepository
        self.stillImageMaterializer = stillImageMaterializer
        self.sceneDetectionService = sceneDetectionService
        self.frameColorStatisticsProvider = frameColorStatisticsProvider
        self.loadSpeechScriptUseCase = loadSpeechScriptUseCase
        self.saveSpeechScriptUseCase = saveSpeechScriptUseCase
    }

    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }

    var transcriptWords: [TranscriptWord] {
        transcriptAssetID.flatMap { transcripts[$0] } ?? []
    }

    var transcriptAssetName: String {
        assets.first { $0.id == transcriptAssetID }?.name ?? "Transcript"
    }

    var captionCues: [CaptionCue] {
        if let cached = captionCuesCache {
            return cached
        }
        captionCuesCache = GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
        return captionCuesCache ?? []
    }

    var currentCaptionCue: CaptionCue? {
        guard isShowingCaptions else { return nil }
        return captionCues.first { $0.range.contains(playheadSeconds) }
    }

    var currentCaption: String? {
        currentCaptionCue?.text
    }

    func captionStyle(for sourceID: UUID?) -> CaptionStyle {
        captionStyleSettings.style(for: sourceID)
    }

    func editCaptionStyleSettings(_ change: (inout CaptionStyleSettings) -> Void) {
        change(&captionStyleSettings)
    }

    var canSplitAtPlayhead: Bool {
        if let selectedAudioClipID {
            return timeline.canSplitAudioClip(id: selectedAudioClipID, at: playheadSeconds)
        }
        return timeline.canSplit(at: playheadSeconds)
    }

    func present(_ error: Error) {
        logger.error("Presented error: \(error.localizedDescription, privacy: .public)")
        errorMessage = error.localizedDescription
    }

    func presentNotice(_ message: String) {
        logger.notice("Presented notice: \(message, privacy: .public)")
        noticeMessage = message
        noticeResetTask?.cancel()
        noticeResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.noticeMessage = nil
        }
    }

    func clearNotice() {
        noticeResetTask?.cancel()
        noticeMessage = nil
    }

    func clearError() {
        errorMessage = nil
    }

    func tearDown() {
        previewTask?.cancel()
        exportTask?.cancel()
        exportQueueTask?.cancel()
        exportStateResetTask?.cancel()
        noticeResetTask?.cancel()
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        player.pause()
    }

    func setExportState(_ state: ExportState) {
        exportState = state
        scheduleExportStateReset(for: state)
    }

    func scheduleExportStateReset(for state: ExportState) {
        exportStateResetTask?.cancel()
        guard case .finished(let url) = state else { return }
        let delay = exportFinishedResetDelay
        exportStateResetTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.exportState == .finished(url) else { return }
            self.exportState = .idle
        }
    }

    func editExportQueue(_ change: (inout ExportQueue) -> Void) {
        change(&exportQueue)
    }

    func beginExportQueueRun(_ task: Task<Void, Never>) -> UUID {
        let runID = UUID()
        exportQueueRunID = runID
        exportQueueTask = task
        return runID
    }

    func endExportQueueRun(_ runID: UUID) {
        guard exportQueueRunID == runID else { return }
        exportQueueRunID = nil
        exportQueueTask = nil
    }

    var runningExportQueueTask: Task<Void, Never>? {
        exportQueueTask
    }

    func setTranscriptWords(_ words: [TranscriptWord], for assetID: UUID) {
        transcripts[assetID] = words
        captionCuesCache = nil
    }

    func editShortcutSettings(_ change: (inout ShortcutSettings) -> Void) {
        change(&shortcutSettings)
    }

    func setShortcutConflicts(_ conflicts: [ShortcutConflict]) {
        shortcutConflicts = conflicts
    }

    func persistAndRefresh() async {
        do {
            try await saveTimelineUseCase.execute(timelines)
            try await projectSettingsRepository.saveActiveTimelineID(activeTimelineID)
            await recordAutomaticVersionIfNeeded()
        } catch {
            present(error)
        }
        await refreshPreview()
    }

    func refreshPreview() async {
        previewTask?.cancel()
        let resumeTime = playheadSeconds
        let task = Task {
            do {
                let item = try await self.playbackService.makePlayerItem(for: self.timeline, canvas: self.canvas, speechRanges: self.captionCues.map(\.range))
                guard !Task.isCancelled else { return }
                self.player.replaceCurrentItem(with: item)
                self.seek(to: min(resumeTime, self.timeline.duration))
            } catch {
                self.present(error)
            }
        }
        previewTask = task
        await task.value
    }

    let logger = Logger(subsystem: "EditReady", category: "Editor")
}
