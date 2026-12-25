import AppKit
import AVFoundation

@MainActor
final class AVMediaThumbnailService: MediaThumbnailService {
    private let mediaLibrary: any MediaLibraryRepository
    private var thumbnailCache: [UUID: NSImage] = [:]

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func thumbnail(for assetID: UUID) async throws -> NSImage? {
        if let cachedImage = thumbnailCache[assetID] {
            return cachedImage
        }
        let url = try await mediaLibrary.url(for: assetID)
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        let asset = AVURLAsset(url: url)
        guard try await !asset.loadTracks(withMediaType: .video).isEmpty else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 160, height: 90)
        let (image, _) = try await generator.image(at: CMTime(seconds: 0.1, preferredTimescale: 600))
        let thumbnailImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        thumbnailCache[assetID] = thumbnailImage
        return thumbnailImage
    }
}
