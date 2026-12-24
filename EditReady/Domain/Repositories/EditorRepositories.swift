import Foundation

nonisolated protocol MediaLibraryRepository {
    func importMedia(from url: URL) async throws -> MediaAsset
    func loadMedia() async throws -> [MediaAsset]
    func url(for assetID: UUID) async throws -> URL
    func delete(assetID: UUID) async throws
}

nonisolated protocol TranscriptRepository {
    func loadTranscripts() async throws -> [UUID: [TranscriptWord]]
    func save(_ words: [TranscriptWord], for assetID: UUID) async throws
    func deleteTranscript(for assetID: UUID) async throws
}

nonisolated protocol TimelineRepository {
    func loadTimelines() async throws -> [Timeline]
    func saveTimelines(_ timelines: [Timeline]) async throws
    func saveActiveTimelineID(_ id: UUID) async throws
    func loadActiveTimelineID() async throws -> UUID?
}

nonisolated struct ExportRangeMarkers: Equatable, Sendable {
    var inPoint: Double?
    var outPoint: Double?

    var isEmpty: Bool {
        inPoint == nil && outPoint == nil
    }
}

nonisolated protocol ProjectSettingsRepository {
    func loadProjectName() async throws -> String?
    func loadExportRangeMarkers() async throws -> ExportRangeMarkers?
    func saveExportRangeMarkers(_ markers: ExportRangeMarkers) async throws
    func saveProjectName(_ name: String) async throws
    func loadLastSpeechScript() async throws -> String?
    func saveLastSpeechScript(_ script: String) async throws
    func loadCanvasSize() async throws -> CanvasSize?
    func saveCanvasSize(_ size: CanvasSize) async throws
    func loadCaptionStyles() async throws -> CaptionStyleSettings?
    func saveCaptionStyles(_ settings: CaptionStyleSettings) async throws
    func loadActiveTimelineID() async throws -> UUID?
    func saveActiveTimelineID(_ id: UUID) async throws
}

nonisolated protocol TimelineVersionRepository {
    func loadVersions() async throws -> [TimelineVersion]
    func save(_ version: TimelineVersion) async throws
    func delete(versionID: UUID) async throws
}

nonisolated protocol ExportHistoryRepository {
    func loadJobs() async throws -> [ExportJob]
    func saveJobs(_ jobs: [ExportJob]) async throws
}

nonisolated protocol ShortcutSettingsRepository {
    func load() async throws -> ShortcutSettings?
    func save(_ settings: ShortcutSettings) async throws
}
