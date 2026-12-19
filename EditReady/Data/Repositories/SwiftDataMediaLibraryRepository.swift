import AVFoundation
import Foundation
import SwiftData

final class SwiftDataMediaLibraryRepository: MediaLibraryRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @MainActor
    func importMedia(from url: URL) async throws -> MediaAsset {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let videoTrack = try await asset.loadTracks(withMediaType: .video).first
        let frameRate: Double
        if let videoTrack {
            frameRate = Double(try await videoTrack.load(.nominalFrameRate))
        } else {
            frameRate = 30
        }
        let model = MediaAssetModel(
            id: UUID(),
            name: url.deletingPathExtension().lastPathComponent,
            duration: duration.isNumeric ? duration.seconds : 0,
            kind: videoTrack == nil ? MediaKind.audio.rawValue : MediaKind.video.rawValue,
            frameRate: frameRate,
            bookmark: try SecurityScopedBookmarks.makeBookmark(for: url)
        )
        modelContext.insert(model)
        try modelContext.save()
        return MediaAssetMapper.toDomain(model)
    }

    @MainActor
    func loadMedia() async throws -> [MediaAsset] {
        let descriptor = FetchDescriptor<MediaAssetModel>(sortBy: [SortDescriptor(\.name)])
        return try modelContext.fetch(descriptor).map(MediaAssetMapper.toDomain)
    }

    @MainActor
    func url(for assetID: UUID) async throws -> URL {
        let descriptor = FetchDescriptor<MediaAssetModel>(predicate: #Predicate { $0.id == assetID })
        guard let model = try modelContext.fetch(descriptor).first else {
            throw MediaAccessError.missingAsset
        }
        return try SecurityScopedBookmarks.resolve(model.bookmark)
    }

    @MainActor
    func delete(assetID: UUID) async throws {
        let descriptor = FetchDescriptor<MediaAssetModel>(predicate: #Predicate { $0.id == assetID })
        for model in try modelContext.fetch(descriptor) {
            modelContext.delete(model)
        }
        try modelContext.save()
    }
}
