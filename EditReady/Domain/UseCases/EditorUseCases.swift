import Foundation

nonisolated struct EditorProject: Equatable, Sendable {
    let name: String
    let media: [MediaAsset]
    let timelines: [Timeline]
    let activeTimelineID: UUID
    let canvas: CanvasSize
    let captionStyles: CaptionStyleSettings

    var activeTimeline: Timeline? {
        timelines.first { $0.id == activeTimelineID }
    }
}

nonisolated enum ProjectNameError: LocalizedError, Equatable {
    case empty

    var errorDescription: String? {
        switch self {
        case .empty:
            return "Project name cannot be empty."
        }
    }
}

nonisolated struct ImportMediaUseCase {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func execute(url: URL) async throws -> MediaAsset {
        try await mediaLibrary.importMedia(from: url)
    }
}

nonisolated struct LoadProjectUseCase {
    private let mediaLibrary: any MediaLibraryRepository
    private let timelineRepository: any TimelineRepository
    private let settingsRepository: any ProjectSettingsRepository

    init(
        mediaLibrary: any MediaLibraryRepository,
        timelineRepository: any TimelineRepository,
        settingsRepository: any ProjectSettingsRepository
    ) {
        self.mediaLibrary = mediaLibrary
        self.timelineRepository = timelineRepository
        self.settingsRepository = settingsRepository
    }

    func execute() async throws -> EditorProject {
        let media = try await mediaLibrary.loadMedia()
        let timelines = try await timelineRepository.loadTimelines()
        let activeTimelineID = try await settingsRepository.loadActiveTimelineID() ?? timelines.first?.id ?? UUID()
        let name = try await settingsRepository.loadProjectName() ?? RenameProjectUseCase.defaultName
        let canvas = try await settingsRepository.loadCanvasSize() ?? CanvasSize.defaultCanvas
        let captionStyles = try await settingsRepository.loadCaptionStyles() ?? CaptionStyleSettings()
        return EditorProject(
            name: name,
            media: media,
            timelines: timelines,
            activeTimelineID: activeTimelineID,
            canvas: canvas,
            captionStyles: captionStyles
        )
    }
}

nonisolated struct RenameProjectUseCase {
    static let defaultName = "Untitled Project"
    static let maximumLength = 80

    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute(_ proposedName: String) async throws -> String {
        let trimmed = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ProjectNameError.empty }
        let normalizedName = String(trimmed.prefix(Self.maximumLength))
        try await settingsRepository.saveProjectName(normalizedName)
        return normalizedName
    }
}

nonisolated struct LoadSpeechScriptUseCase {
    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute() async throws -> String? {
        try await settingsRepository.loadLastSpeechScript()
    }
}

nonisolated struct SaveSpeechScriptUseCase {
    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute(_ script: String) async throws {
        let trimmed = script.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try await settingsRepository.saveLastSpeechScript(trimmed)
    }
}

nonisolated struct SaveCanvasUseCase {
    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute(_ size: CanvasSize) async throws -> CanvasSize {
        try await settingsRepository.saveCanvasSize(size)
        return size
    }
}

nonisolated struct SaveCaptionStylesUseCase {
    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute(_ settings: CaptionStyleSettings) async throws -> CaptionStyleSettings {
        try await settingsRepository.saveCaptionStyles(settings)
        return settings
    }
}

nonisolated struct SaveTimelineUseCase {
    private let timelineRepository: any TimelineRepository

    init(timelineRepository: any TimelineRepository) {
        self.timelineRepository = timelineRepository
    }

    func execute(_ timelines: [Timeline]) async throws {
        try await timelineRepository.saveTimelines(timelines)
    }
}

nonisolated struct SaveActiveTimelineIDUseCase {
    private let settingsRepository: any ProjectSettingsRepository

    init(settingsRepository: any ProjectSettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func execute(_ id: UUID) async throws {
        try await settingsRepository.saveActiveTimelineID(id)
    }
}

nonisolated struct RemoveMediaUseCase {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func execute(assetID: UUID) async throws {
        try await mediaLibrary.delete(assetID: assetID)
    }
}

nonisolated struct ResolveMediaURLUseCase {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func execute(assetID: UUID) async throws -> URL {
        try await mediaLibrary.url(for: assetID)
    }
}
