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
    private(set) var assets: [MediaAsset] = []
    private(set) var timeline: Timeline = .empty
    private(set) var projectName = RenameProjectUseCase.defaultName
    private(set) var canvas: CanvasSize = .defaultCanvas
    private(set) var captionStyleSettings = CaptionStyleSettings()
    private(set) var shortcutSettings: ShortcutSettings = .default
    private(set) var shortcutConflicts: [ShortcutConflict] = []
    var shortcutValidationMessage: String?
    private(set) var player = AVPlayer()
    private(set) var playheadSeconds: Double = 0
    private(set) var isPlaying = false
    private(set) var exportState: ExportState = .idle
    private(set) var exportQueue = ExportQueue()
    private(set) var errorMessage: String?
    private(set) var noticeMessage: String?
    private(set) var transcripts: [UUID: [TranscriptWord]] = [:]
    private(set) var transcriptAssetID: UUID?
    private(set) var isTranscribing = false
    private(set) var isShowingCaptions = false
    private(set) var thumbnails: [UUID: NSImage] = [:]
    private(set) var waveforms: [UUID: [Float]] = [:]
    private(set) var versions: [TimelineVersion] = []
    var selectedClipIDs: Set<UUID> = []
    var selectedClipID: UUID? {
        get { selectedClipIDs.count == 1 ? selectedClipIDs.first : nil }
        set { selectedClipIDs = newValue.map { [$0] } ?? [] }
    }
    var selectedAudioClipID: UUID?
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

    private let importMediaUseCase: ImportMediaUseCase
    private let loadProjectUseCase: LoadProjectUseCase
    private let saveTimelineUseCase: SaveTimelineUseCase
    private let removeMediaUseCase: RemoveMediaUseCase
    let resolveMediaURLUseCase: ResolveMediaURLUseCase
    private let renameProjectUseCase: RenameProjectUseCase
    private let saveCanvasUseCase: SaveCanvasUseCase
    let saveCaptionStylesUseCase: SaveCaptionStylesUseCase
    let projectSettingsRepository: any ProjectSettingsRepository
    let loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase
    let saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase
    let timelineVersionRepository: any TimelineVersionRepository
    let exportHistoryRepository: any ExportHistoryRepository
    let transcriptRepository: any TranscriptRepository
    private let playbackService: any TimelinePlaybackService
    let exportService: any TimelineExportService
    let motionGraphicsExportService: any MotionGraphicsExportService
    private let transcriptionService: any TranscriptionService
    let documentExportService: any DocumentExportService
    private let thumbnailService: any MediaThumbnailService
    private let waveformService: any WaveformService
    let generationConfigurationStore: any GenerationConfigurationStore
    let generationProviderFactory: any GenerationProviderFactory
    let generationApprovalRepository: any GenerationApprovalRepository
    let stillImageMaterializer: any StillImageMaterializer
    let sceneDetectionService: any SceneDetectionService
    let frameColorStatisticsProvider: any FrameColorStatisticsProviding
    let loadSpeechScriptUseCase: LoadSpeechScriptUseCase
    let saveSpeechScriptUseCase: SaveSpeechScriptUseCase
    private let logger = Logger(subsystem: "EditReady", category: "Editor")
    private static let waveformBucketCount = 240

    private var timeObserver: Any?
    private var previewTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var exportQueueTask: Task<Void, Never>?
    private var exportQueueRunID: UUID?
    private var exportStateResetTask: Task<Void, Never>?
    private var noticeResetTask: Task<Void, Never>?
    var exportFinishedResetDelay: Duration = .seconds(8)
    private var history = TimelineHistory()
    private var lastAutomaticSnapshot: Timeline?
    private var isTrimming = false
    var isAdjustingColor = false
    var colorPreviewTask: Task<Void, Never>?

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
        GenerateCaptionsUseCase().execute(timeline: timeline, transcripts: transcripts)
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

    func isAssetInUse(_ asset: MediaAsset) -> Bool {
        if timelineUsesAsset(asset.id) { return true }
        return versions.contains { version in
            version.timeline.clips.contains { $0.assetID == asset.id }
                || version.timeline.audioTracks.contains { track in
                    track.contains { $0.assetID == asset.id }
                }
        }
    }

    private func timelineUsesAsset(_ assetID: UUID) -> Bool {
        timeline.clips.contains { $0.assetID == assetID }
            || timeline.audioTracks.contains { track in track.contains { $0.assetID == assetID } }
    }

    func selectClip(id: UUID) {
        selectedClipIDs = [id]
        selectedAudioClipID = nil
        selectedTitleID = nil
    }

    func toggleClipSelection(id: UUID) {
        selectedAudioClipID = nil
        selectedTitleID = nil
        if selectedClipIDs.contains(id) {
            selectedClipIDs.remove(id)
        } else {
            selectedClipIDs.insert(id)
        }
    }

    func selectAllClips() {
        selectedAudioClipID = nil
        selectedTitleID = nil
        selectedClipIDs = Set(timeline.clips.map(\.id))
    }

    func selectAudioClip(id: UUID) {
        selectedAudioClipID = id
        selectedClipID = nil
        selectedTitleID = nil
    }

    func selectTitle(id: UUID) {
        selectedTitleID = id
        selectedClipID = nil
        selectedAudioClipID = nil
    }

    func load() async {
        var projectLoadError: Error?
        do {
            let project = try await loadProjectUseCase.execute()
            projectName = project.name
            canvas = project.canvas
            captionStyleSettings = project.captionStyles
            assets = project.media
            timeline = project.timeline
        } catch {
            projectLoadError = error
        }
        installTimeObserver()
        await loadTranscripts()
        await loadExportRangeMarkers()
        await loadVersions()
        await loadShortcutSettings()
        await loadExportHistory()
        await refreshPreview()
        await loadThumbnails(for: assets)
        await loadWaveforms(for: assets)
        if let projectLoadError {
            present(projectLoadError)
        }
    }

    func newProject() async {
        recordHistory()
        editTimeline { $0 = .empty }
        transcripts = [:]
        transcriptAssetID = nil
        isShowingCaptions = false
        player.replaceCurrentItem(with: nil)
        do {
            projectName = try await renameProjectUseCase.execute(RenameProjectUseCase.defaultName)
        } catch {
            present(error)
        }
        await persistAndRefresh()
    }

    func renameProject(to proposedName: String) async {
        do {
            projectName = try await renameProjectUseCase.execute(proposedName)
        } catch {
            present(error)
        }
    }

    func setCanvas(_ preset: CanvasPreset) async {
        do {
            canvas = try await saveCanvasUseCase.execute(preset.canvasSize)
            await refreshPreview()
        } catch {
            present(error)
        }
    }

    @discardableResult
    func importMedia(from urls: [URL]) async -> [MediaAsset] {
        var importedAssets: [MediaAsset] = []
        for url in urls {
            do {
                importedAssets.append(try await importMediaUseCase.execute(url: url))
            } catch {
                present(error)
            }
        }
        assets.append(contentsOf: importedAssets)
        await loadThumbnails(for: importedAssets)
        await loadWaveforms(for: importedAssets)
        return importedAssets
    }

    func waveform(for clip: TimelineClip) -> [Float]? {
        waveforms[clip.assetID]
    }

    func waveform(for audioClip: TimelineAudioClip) -> [Float]? {
        waveforms[audioClip.assetID]
    }

    func selectAsset(_ asset: MediaAsset) {
        selectedAssetID = asset.id
        if transcripts[asset.id] != nil {
            transcriptAssetID = asset.id
        }
    }

    func removeAsset(_ asset: MediaAsset) async {
        guard !isAssetInUse(asset) else {
            errorMessage = "This media is used on the timeline. Remove its clips first."
            return
        }
        do {
            try await removeMediaUseCase.execute(assetID: asset.id)
            assets.removeAll { $0.id == asset.id }
            transcripts[asset.id] = nil
            do {
                try await transcriptRepository.deleteTranscript(for: asset.id)
            } catch {
                present(error)
            }
            thumbnails[asset.id] = nil
            waveforms[asset.id] = nil
            if transcriptAssetID == asset.id { transcriptAssetID = nil }
            if selectedAssetID == asset.id { selectedAssetID = nil }
        } catch {
            present(error)
        }
    }

    func mediaURL(for asset: MediaAsset) async -> URL? {
        do {
            return try await resolveMediaURLUseCase.execute(assetID: asset.id)
        } catch {
            present(error)
            return nil
        }
    }

    func addAssetToTimeline(_ asset: MediaAsset) async {
        guard asset.kind == .video else {
            await addAudioAssetToTimeline(asset)
            return
        }
        recordHistory()
        timeline.append(
            TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: asset.duration))
        )
        await persistAndRefresh()
    }

    @discardableResult
    func deleteSelectedClip() async -> AgentActionOutcome {
        if let selectedTitleID {
            await deleteTitle(id: selectedTitleID)
            return .performed
        }
        if let selectedAudioClipID {
            await deleteAudioClip(id: selectedAudioClipID)
            return .performed
        }
        guard !selectedClipIDs.isEmpty else {
            return .skipped("Select a clip, audio clip or title first.")
        }
        await deleteClips(ids: selectedClipIDs)
        return .performed
    }

    func deleteClips(ids: Set<UUID>) async {
        guard !ids.isEmpty else { return }
        recordHistory()
        for id in ids {
            timeline.delete(clipID: id)
        }
        selectedClipIDs.subtract(ids)
        await persistAndRefresh()
    }

    func deleteClip(id: UUID) async {
        recordHistory()
        timeline.delete(clipID: id)
        selectedClipIDs.remove(id)
        await persistAndRefresh()
    }

    @discardableResult
    func splitAtPlayhead() async -> AgentActionOutcome {
        guard canSplitAtPlayhead else {
            return .skipped("Nothing to split at the playhead.")
        }
        if selectedAudioClipID != nil {
            return await splitAudioAtPlayhead()
        }
        recordHistory()
        guard timeline.split(at: playheadSeconds) else {
            return .skipped("Nothing to split at the playhead.")
        }
        await persistAndRefresh()
        return .performed
    }

    @discardableResult
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a clip first.")
        }
        guard canMoveClip(id: selectedClipID, offset: offset) else {
            return .skipped(
                offset < 0
                    ? "The selected clip is already first."
                    : "The selected clip is already last."
            )
        }
        await moveClip(id: selectedClipID, offset: offset)
        return .performed
    }

    func moveClip(id: UUID, offset: Int) async {
        recordHistory()
        timeline.move(clipID: id, offset: offset)
        await persistAndRefresh()
    }

    func canMoveClip(id: UUID, offset: Int) -> Bool {
        guard let index = timeline.index(of: id) else { return false }
        return timeline.clips.indices.contains(index + offset)
    }

    func canMoveSelectedClip(offset: Int) -> Bool {
        guard let selectedClipID else { return false }
        return canMoveClip(id: selectedClipID, offset: offset)
    }

    func trimClip(id: UUID, edge: TimelineClipEdge, by delta: Double) {
        guard let assetID = timeline.clips.first(where: { $0.id == id })?.assetID,
              let asset = assets.first(where: { $0.id == assetID }) else { return }
        if !isTrimming {
            recordHistory()
            isTrimming = true
        }
        timeline.trim(clipID: id, edge: edge, by: delta, assetDuration: asset.duration)
    }

    func commitTrim() async {
        isTrimming = false
        await persistAndRefresh()
    }

    @discardableResult
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a video clip first.")
        }
        let beforeTrim = timeline
        trimClip(id: selectedClipID, edge: edge, by: seconds)
        await commitTrim()
        return timeline == beforeTrim
            ? .skipped("The selected clip cannot be trimmed further in that direction.")
            : .performed
    }

    func addAudioTrack() async {
        recordHistory()
        timeline.addAudioTrack()
        await persistAndRefresh()
    }

    func removeAudioTrack(at trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex),
              timeline.audioTracks.count > 1 else { return }
        guard timeline.audioTracks[trackIndex].isEmpty else {
            errorMessage = "Delete the clips on this audio track first."
            return
        }
        recordHistory()
        timeline.removeAudioTrack(at: trackIndex)
        await persistAndRefresh()
    }

    func firstAvailableAudioTrackIndex(at time: Double) -> Int? {
        timeline.audioTracks.indices.first { trackIndex in
            !timeline.audioTracks[trackIndex].contains { $0.timelineRange.contains(time) }
        }
    }

    func addAudioAssetToTimeline(_ asset: MediaAsset) async {
        guard let trackIndex = firstAvailableAudioTrackIndex(at: playheadSeconds) else {
            errorMessage = "Every audio track is occupied at the playhead. Add an audio track first."
            return
        }
        await addAudioAssetToTimeline(asset, trackIndex: trackIndex)
    }

    func addAudioAssetToTimeline(_ asset: MediaAsset, trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex) else {
            errorMessage = "That audio track no longer exists."
            return
        }
        let audioClip = TimelineAudioClip(
            assetID: asset.id,
            sourceRange: TimeRange(start: 0, duration: asset.duration),
            timelineStart: playheadSeconds
        )
        guard !timeline.overlapsAudioClip(audioClip, trackIndex: trackIndex) else {
            errorMessage = "That audio track is already occupied at the playhead."
            return
        }
        recordHistory()
        timeline.appendAudioClip(audioClip, trackIndex: trackIndex)
        selectedAudioClipID = audioClip.id
        selectedClipID = nil
        await persistAndRefresh()
    }

    func deleteAudioClip(id: UUID) async {
        recordHistory()
        timeline.deleteAudioClip(id: id)
        if selectedAudioClipID == id { selectedAudioClipID = nil }
        await persistAndRefresh()
    }

    func canMoveAudioClip(id: UUID, toTimelineStart start: Double) -> Bool {
        guard let clip = timeline.audioClip(id: id),
              let trackIndex = timeline.audioTrackIndex(of: id) else { return false }
        var candidate = clip
        candidate.timelineStart = max(0, start)
        return !timeline.overlapsAudioClip(candidate, trackIndex: trackIndex)
    }

    func moveAudioClip(id: UUID, toTimelineStart start: Double) async {
        guard let clip = timeline.audioClip(id: id), abs(clip.timelineStart - start) > 0.001 else { return }
        guard canMoveAudioClip(id: id, toTimelineStart: start) else {
            errorMessage = "Audio clips cannot overlap on the same track."
            return
        }
        recordHistory()
        timeline.moveAudioClip(id: id, toTimelineStart: start)
        await persistAndRefresh()
    }

    func trimAudioClip(id: UUID, edge: TimelineClipEdge, by delta: Double) {
        guard let assetID = timeline.audioClip(id: id)?.assetID,
              let asset = assets.first(where: { $0.id == assetID }) else { return }
        if !isTrimming {
            recordHistory()
            isTrimming = true
        }
        timeline.trimAudioClip(id: id, edge: edge, by: delta, assetDuration: asset.duration)
    }

    @discardableResult
    func splitAudioAtPlayhead() async -> AgentActionOutcome {
        guard let selectedAudioClipID, canSplitAtPlayhead else {
            return .skipped("Nothing to split at the playhead.")
        }
        recordHistory()
        guard timeline.splitAudioClip(id: selectedAudioClipID, at: playheadSeconds) else {
            return .skipped("Nothing to split at the playhead.")
        }
        await persistAndRefresh()
        return .performed
    }

    @discardableResult
    func undo() async -> AgentActionOutcome {
        guard let previous = history.undo(current: timeline) else {
            return .skipped("Nothing to undo.")
        }
        timeline = previous
        await persistAndRefresh()
        return .performed
    }

    @discardableResult
    func redo() async -> AgentActionOutcome {
        guard let next = history.redo(current: timeline) else {
            return .skipped("Nothing to redo.")
        }
        timeline = next
        await persistAndRefresh()
        return .performed
    }

    func togglePlayback() {
        guard !timeline.isEmpty else {
            isPlaying = false
            return
        }
        if player.rate > 0 {
            player.pause()
        } else {
            if playheadSeconds >= timeline.duration - 0.01 {
                seek(to: 0)
            }
            player.play()
        }
        isPlaying = player.rate > 0
    }

    func seek(to seconds: Double) {
        let clamped = min(max(0, seconds), timeline.duration)
        playheadSeconds = clamped
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600))
    }

    func skip(by seconds: Double) {
        seek(to: playheadSeconds + seconds)
    }

    func toggleCaptions() {
        setCaptionsVisible(!isShowingCaptions)
    }

    @discardableResult
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome {
        isShowingCaptions = visible
        return .performed
    }

    @discardableResult
    func transcribeSelectedAsset() async -> AgentActionOutcome {
        guard let selectedAssetID, let asset = assets.first(where: { $0.id == selectedAssetID }) else {
            errorMessage = "Select a media item first."
            return .skipped("Select a media item first.")
        }
        guard !isTranscribing else {
            return .skipped("Transcription is already running.")
        }
        return await transcribe(asset)
    }

    @discardableResult
    func transcribe(_ asset: MediaAsset) async -> AgentActionOutcome {
        isTranscribing = true
        transcriptAssetID = asset.id
        defer { isTranscribing = false }
        do {
            let words = try await transcriptionService.transcribe(assetID: asset.id)
            transcripts[asset.id] = words
            await persistTranscript(words, for: asset.id)
            await loadWaveforms(for: [asset])
            return .performed
        } catch {
            present(error)
            return .skipped(error.localizedDescription)
        }
    }

    func deleteWord(assetID: UUID, wordID: UUID) async {
        guard let word = transcripts[assetID]?.first(where: { $0.id == wordID }) else { return }
        recordHistory()
        timeline.cutSource(assetID: assetID, range: word.sourceRange)
        transcripts[assetID]?.removeAll { $0.id == wordID }
        await persistTranscript(transcripts[assetID] ?? [], for: assetID)
        await persistAndRefresh()
    }

    func deleteWord(_ wordID: UUID) async {
        guard let transcriptAssetID else { return }
        await deleteWord(assetID: transcriptAssetID, wordID: wordID)
    }

    @discardableResult
    func removeFillerWords(assetID: UUID) async -> AgentActionOutcome {
        guard let words = transcripts[assetID] else {
            return .skipped("Transcribe media first.")
        }
        let fillerWords = DetectFillerWordsUseCase().execute(words: words)
        guard !fillerWords.isEmpty else {
            errorMessage = "No filler words found in this transcript."
            return .skipped("No filler words found in this transcript.")
        }
        recordHistory()
        for word in fillerWords {
            timeline.cutSource(assetID: assetID, range: word.sourceRange)
        }
        let fillerIDs = Set(fillerWords.map(\.id))
        transcripts[assetID]?.removeAll { fillerIDs.contains($0.id) }
        await persistTranscript(transcripts[assetID] ?? [], for: assetID)
        await persistAndRefresh()
        return .performed
    }

    @discardableResult
    func removeFillerWordsFromTranscript() async -> AgentActionOutcome {
        switch await transcriptAssetForCleanup() {
        case .asset(let assetID):
            return await removeFillerWords(assetID: assetID)
        case .unavailable(let reason):
            return .skipped(reason)
        }
    }

    func transcriptAssetForCleanup() async -> TranscriptCleanupTarget {
        if let transcriptAssetID {
            return .asset(transcriptAssetID)
        }
        if let asset = cleanupTargetAsset() {
            if transcripts[asset.id] != nil {
                transcriptAssetID = asset.id
                return .asset(asset.id)
            }
            switch await transcribe(asset) {
            case .performed:
                return transcriptAssetID.map { .asset($0) } ?? .unavailable("Transcribe media first.")
            case .skipped(let reason):
                return .unavailable(reason)
            case .answered:
                return .unavailable("Transcribe media first.")
            }
        }
        if let existing = assetWithLoadedTranscript() {
            transcriptAssetID = existing
            return .asset(existing)
        }
        return .unavailable("Select a media item first.")
    }

    private func assetWithLoadedTranscript() -> UUID? {
        let timelineAssetIDs = Set(timeline.clips.map(\.assetID))
        let candidates = assets.filter { transcripts[$0.id] != nil }
        if let onTimeline = candidates.first(where: { timelineAssetIDs.contains($0.id) }) {
            return onTimeline.id
        }
        return candidates.count == 1 ? candidates.first?.id : nil
    }

    private func cleanupTargetAsset() -> MediaAsset? {
        if let selectedAssetID, let asset = assets.first(where: { $0.id == selectedAssetID }) {
            return asset
        }
        if let selectedClipID,
           let clip = timeline.clips.first(where: { $0.id == selectedClipID }),
           let asset = assets.first(where: { $0.id == clip.assetID }) {
            return asset
        }
        if assets.count == 1 {
            return assets.first
        }
        return nil
    }

    func seekToWord(assetID: UUID, wordID: UUID) {
        guard let word = transcripts[assetID]?.first(where: { $0.id == wordID }) else { return }
        for index in timeline.clips.indices {
            let clip = timeline.clips[index]
            guard clip.assetID == assetID, clip.sourceRange.contains(word.sourceRange.start) else { continue }
            let timelineRange = timeline.timelineRange(ofClipAt: index)
            seek(to: timelineRange.start + (word.sourceRange.start - clip.sourceRange.start))
            return
        }
    }

    func seekToWord(_ wordID: UUID) {
        guard let transcriptAssetID else { return }
        seekToWord(assetID: transcriptAssetID, wordID: wordID)
    }

    func startExport(to url: URL, includeCaptions: Bool) {
        exportTask?.cancel()
        exportTask = Task {
            await exportVideo(to: url, captions: includeCaptions ? captionCues : [])
        }
    }

    func cancelExport() {
        exportTask?.cancel()
        exportTask = nil
        cancelActiveExport()
        exportState = .idle
    }

    func exportVideo(to url: URL) async {
        await exportVideo(to: url, captions: [])
    }

    func exportVideoWithCaptions(to url: URL) async {
        await exportVideo(to: url, captions: captionCues)
    }

    private func exportVideo(to url: URL, captions: [CaptionCue]) async {
        guard !timeline.isEmpty else {
            errorMessage = "Add clips to the timeline before exporting."
            return
        }
        exportState = .exporting
        do {
            let finishedURL = try await exportService.export(timeline: timeline, captions: captions, captionStyles: captionStyleSettings, range: effectiveExportRange, target: exportTarget, canvas: canvas, to: url)
            guard !Task.isCancelled else {
                exportState = .idle
                return
            }
            setExportState(.finished(finishedURL))
            reportIfExportMissedTarget(finishedURL, target: exportTarget)
        } catch {
            guard !Task.isCancelled else {
                exportState = .idle
                return
            }
            exportState = .failed(error.localizedDescription)
            present(error)
        }
        exportTask = nil
    }

    func exportCaptions(to url: URL) async {
        guard !captionCues.isEmpty else {
            errorMessage = "No captions yet. Transcribe a clip first."
            return
        }
        let rangedTimeline = timeline.trimmed(to: effectiveExportRange)
        let cues = GenerateCaptionsUseCase().execute(timeline: rangedTimeline, transcripts: transcripts)
        do {
            try await documentExportService.write(FormatSRTUseCase().execute(cues), to: url)
        } catch {
            present(error)
        }
    }

    func exportEDL(to url: URL) async {
        guard !timeline.isEmpty else {
            errorMessage = "Add clips to the timeline before exporting."
            return
        }
        let frameRate = timeline.clips
            .compactMap { clip in assets.first { $0.id == clip.assetID }?.frameRate }
            .first ?? 30
        let edl = GenerateEDLUseCase().execute(
            timeline: timeline.trimmed(to: effectiveExportRange),
            assets: assets,
            frameRate: frameRate
        )
        do {
            try await documentExportService.write(edl, to: url)
        } catch {
            present(error)
        }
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

    func recordHistory() {
        history.record(timeline)
    }

    func editTimeline(_ change: (inout Timeline) -> Void) {
        change(&timeline)
    }

    func editVersions(_ change: (inout [TimelineVersion]) -> Void) {
        change(&versions)
    }

    func setExportState(_ state: ExportState) {
        exportState = state
        scheduleExportStateReset(for: state)
    }

    private func scheduleExportStateReset(for state: ExportState) {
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
    }

    func editShortcutSettings(_ change: (inout ShortcutSettings) -> Void) {
        change(&shortcutSettings)
    }

    func setShortcutConflicts(_ conflicts: [ShortcutConflict]) {
        shortcutConflicts = conflicts
    }

    func rememberAutomaticSnapshot(_ timeline: Timeline?) {
        lastAutomaticSnapshot = timeline
    }

    func isTimelineAtAutomaticSnapshot() -> Bool {
        timeline == lastAutomaticSnapshot
    }

    private func loadThumbnails(for assets: [MediaAsset]) async {
        for asset in assets where thumbnails[asset.id] == nil {
            do {
                if let thumbnail = try await thumbnailService.thumbnail(for: asset.id) {
                    thumbnails[asset.id] = thumbnail
                }
            } catch {
                logger.error(
                    "Thumbnail failed for \(asset.name, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    private func loadWaveforms(for assets: [MediaAsset]) async {
        for asset in assets where waveforms[asset.id] == nil
            && (asset.kind == .audio || transcripts[asset.id] != nil) {
            do {
                waveforms[asset.id] = try await waveformService.peaks(
                    for: asset.id,
                    bucketCount: Self.waveformBucketCount
                )
            } catch {
                logger.error(
                    "Waveform failed for \(asset.name, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    func loadTranscripts() async {
        do {
            transcripts = try await transcriptRepository.loadTranscripts()
        } catch {
            present(error)
        }
    }

    func persistTranscript(_ words: [TranscriptWord], for assetID: UUID) async {
        do {
            try await transcriptRepository.save(words, for: assetID)
        } catch {
            present(error)
        }
    }

    func persistAndRefresh() async {
        do {
            try await saveTimelineUseCase.execute(timeline)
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
                let item = try await self.playbackService.makePlayerItem(for: self.timeline, canvas: self.canvas)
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

    private func installTimeObserver() {
        guard timeObserver == nil else { return }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let viewModel = self else { return }
            Task { @MainActor in
                guard time.seconds.isFinite else { return }
                viewModel.playheadSeconds = time.seconds
                viewModel.isPlaying = viewModel.player.rate > 0
            }
        }
    }
}
