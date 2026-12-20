import Foundation

nonisolated protocol MediaLibraryRepository {
    func importMedia(from url: URL) async throws -> MediaAsset
    func loadMedia() async throws -> [MediaAsset]
    func url(for assetID: UUID) async throws -> URL
    func delete(assetID: UUID) async throws
}

nonisolated protocol TimelineRepository {
    func loadTimeline() async throws -> Timeline
    func save(_ timeline: Timeline) async throws
}

nonisolated protocol ProjectSettingsRepository {
    func loadProjectName() async throws -> String?
    func saveProjectName(_ name: String) async throws
    func loadLastSpeechScript() async throws -> String?
    func saveLastSpeechScript(_ script: String) async throws
    func loadCanvasSize() async throws -> CanvasSize?
    func saveCanvasSize(_ size: CanvasSize) async throws
    func loadCaptionStyles() async throws -> CaptionStyleSettings?
    func saveCaptionStyles(_ settings: CaptionStyleSettings) async throws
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
