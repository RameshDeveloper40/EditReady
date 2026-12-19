import AppKit
import AVFoundation
import Foundation
import Observation
import OSLog

@Observable
final class EditorViewModel {
    private(set) var assets: [MediaAsset] = []
    private(set) var timeline: Timeline = .empty
    private(set) var player = AVPlayer()
    private(set) var playheadSeconds: Double = 0
    private(set) var isPlaying = false
    private(set) var exportState: ExportState = .idle
    private(set) var errorMessage: String?
    private(set) var transcripts: [UUID: [TranscriptWord]] = [:]
    private(set) var transcriptAssetID: UUID?
    private(set) var isTranscribing = false
    private(set) var isShowingCaptions = false
    private(set) var thumbnails: [UUID: NSImage] = [:]
    var selectedClipID: UUID?
    var selectedAssetID: UUID?

    private let importMediaUseCase: ImportMediaUseCase
    private let loadProjectUseCase: LoadProjectUseCase
    private let saveTimelineUseCase: SaveTimelineUseCase
    private let removeMediaUseCase: RemoveMediaUseCase
    private let resolveMediaURLUseCase: ResolveMediaURLUseCase
    private let playbackService: any TimelinePlaybackService
    private let exportService: any TimelineExportService
    private let transcriptionService: any TranscriptionService
    private let documentExportService: any DocumentExportService
    private let thumbnailService: any MediaThumbnailService
    private let logger = Logger(subsystem: "EditReady", category: "Editor")

    private var timeObserver: Any?
    private var previewTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var history = TimelineHistory()
    private var isTrimming = false

    init(
        importMediaUseCase: ImportMediaUseCase,
        loadProjectUseCase: LoadProjectUseCase,
        saveTimelineUseCase: SaveTimelineUseCase,
        removeMediaUseCase: RemoveMediaUseCase,
        resolveMediaURLUseCase: ResolveMediaURLUseCase,
        playbackService: any TimelinePlaybackService,
        exportService: any TimelineExportService,
        transcriptionService: any TranscriptionService,
        documentExportService: any DocumentExportService,
        thumbnailService: any MediaThumbnailService
    ) {
        self.importMediaUseCase = importMediaUseCase
        self.loadProjectUseCase = loadProjectUseCase
        self.saveTimelineUseCase = saveTimelineUseCase
        self.removeMediaUseCase = removeMediaUseCase
        self.resolveMediaURLUseCase = resolveMediaURLUseCase
        self.playbackService = playbackService
        self.exportService = exportService
        self.transcriptionService = transcriptionService
        self.documentExportService = documentExportService
        self.thumbnailService = thumbnailService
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

    var currentCaption: String? {
        guard isShowingCaptions else { return nil }
        return captionCues.first { $0.range.contains(playheadSeconds) }?.text
    }

    var canSplitAtPlayhead: Bool {
        timeline.clips.indices.contains { timeline.timelineRange(ofClipAt: $0).contains(playheadSeconds) }
    }

    func isAssetInUse(_ asset: MediaAsset) -> Bool {
        timeline.clips.contains { $0.assetID == asset.id }
    }

    func load() async {
        do {
            let project = try await loadProjectUseCase.execute()
            assets = project.media
            timeline = project.timeline
            installTimeObserver()
            await refreshPreview()
            await loadThumbnails(for: project.media)
        } catch {
            present(error)
        }
    }

    func importMedia(from urls: [URL]) async {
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
            thumbnails[asset.id] = nil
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
        recordHistory()
        timeline.append(
            TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: asset.duration))
        )
        await persistAndRefresh()
    }

    func deleteSelectedClip() async {
        guard let selectedClipID else { return }
        await deleteClip(id: selectedClipID)
    }

    func deleteClip(id: UUID) async {
        recordHistory()
        timeline.delete(clipID: id)
        if selectedClipID == id {
            selectedClipID = nil
        }
        await persistAndRefresh()
    }

    func splitAtPlayhead() async {
        guard canSplitAtPlayhead else { return }
        recordHistory()
        guard timeline.split(at: playheadSeconds) else { return }
        await persistAndRefresh()
    }

    func moveSelectedClip(offset: Int) async {
        guard let selectedClipID else { return }
        await moveClip(id: selectedClipID, offset: offset)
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

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async {
        guard let selectedClipID else { return }
        trimClip(id: selectedClipID, edge: edge, by: seconds)
        await commitTrim()
    }

    func undo() async {
        guard let previous = history.undo(current: timeline) else { return }
        timeline = previous
        await persistAndRefresh()
    }

    func redo() async {
        guard let next = history.redo(current: timeline) else { return }
        timeline = next
        await persistAndRefresh()
    }

    func togglePlayback() {
        if player.rate > 0 {
            player.pause()
            isPlaying = false
            return
        }
        if playheadSeconds >= timeline.duration - 0.01 {
            seek(to: 0)
        }
        player.play()
        isPlaying = true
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

    func setCaptionsVisible(_ visible: Bool) {
        isShowingCaptions = visible
    }

    func transcribeSelectedAsset() async {
        guard let selectedAssetID, let asset = assets.first(where: { $0.id == selectedAssetID }) else {
            errorMessage = "Select a media item first."
            return
        }
        await transcribe(asset)
    }

    func transcribe(_ asset: MediaAsset) async {
        isTranscribing = true
        transcriptAssetID = asset.id
        defer { isTranscribing = false }
        do {
            transcripts[asset.id] = try await transcriptionService.transcribe(assetID: asset.id)
        } catch {
            present(error)
        }
    }

    func deleteWord(assetID: UUID, wordID: UUID) async {
        guard let word = transcripts[assetID]?.first(where: { $0.id == wordID }) else { return }
        recordHistory()
        timeline.cutSource(assetID: assetID, range: word.sourceRange)
        transcripts[assetID]?.removeAll { $0.id == wordID }
        await persistAndRefresh()
    }

    func deleteWord(_ wordID: UUID) async {
        guard let transcriptAssetID else { return }
        await deleteWord(assetID: transcriptAssetID, wordID: wordID)
    }

    func removeFillerWords(assetID: UUID) async {
        guard let words = transcripts[assetID] else { return }
        let fillerWords = DetectFillerWordsUseCase().execute(words: words)
        guard !fillerWords.isEmpty else {
            errorMessage = "No filler words found in this transcript."
            return
        }
        recordHistory()
        for word in fillerWords {
            timeline.cutSource(assetID: assetID, range: word.sourceRange)
        }
        let fillerIDs = Set(fillerWords.map(\.id))
        transcripts[assetID]?.removeAll { fillerIDs.contains($0.id) }
        await persistAndRefresh()
    }

    func removeFillerWordsFromTranscript() async {
        guard let transcriptAssetID else { return }
        await removeFillerWords(assetID: transcriptAssetID)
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
            let finishedURL = try await exportService.export(timeline: timeline, captions: captions, to: url)
            guard !Task.isCancelled else {
                exportState = .idle
                return
            }
            exportState = .finished(finishedURL)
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
        let cues = captionCues
        guard !cues.isEmpty else {
            errorMessage = "No captions yet. Transcribe a clip first."
            return
        }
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
        let edl = GenerateEDLUseCase().execute(timeline: timeline, assets: assets, frameRate: frameRate)
        do {
            try await documentExportService.write(edl, to: url)
        } catch {
            present(error)
        }
    }

    func present(_ error: Error) {
        errorMessage = error.localizedDescription
    }

    func clearError() {
        errorMessage = nil
    }

    func tearDown() {
        previewTask?.cancel()
        exportTask?.cancel()
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        player.pause()
    }

    private func recordHistory() {
        history.record(timeline)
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

    private func persistAndRefresh() async {
        do {
            try await saveTimelineUseCase.execute(timeline)
        } catch {
            present(error)
        }
        await refreshPreview()
    }

    private func refreshPreview() async {
        previewTask?.cancel()
        let resumeTime = playheadSeconds
        let task = Task {
            do {
                let item = try await self.playbackService.makePlayerItem(for: self.timeline)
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
                if viewModel.player.rate == 0, viewModel.playheadSeconds >= viewModel.timeline.duration - 0.05 {
                    viewModel.isPlaying = false
                }
            }
        }
    }
}
