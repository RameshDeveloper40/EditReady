import Foundation

nonisolated struct EditorProject: Equatable, Sendable {
    let media: [MediaAsset]
    let timeline: Timeline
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

    init(mediaLibrary: any MediaLibraryRepository, timelineRepository: any TimelineRepository) {
        self.mediaLibrary = mediaLibrary
        self.timelineRepository = timelineRepository
    }

    func execute() async throws -> EditorProject {
        let media = try await mediaLibrary.loadMedia()
        let timeline = try await timelineRepository.loadTimeline()
        return EditorProject(media: media, timeline: timeline)
    }
}

nonisolated struct SaveTimelineUseCase {
    private let timelineRepository: any TimelineRepository

    init(timelineRepository: any TimelineRepository) {
        self.timelineRepository = timelineRepository
    }

    func execute(_ timeline: Timeline) async throws {
        try await timelineRepository.save(timeline)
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
