import AppKit
import AVFoundation

struct AVMediaThumbnailService: MediaThumbnailService {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func thumbnail(for assetID: UUID) async throws -> NSImage? {
        let url = try await mediaLibrary.url(for: assetID)
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        let asset = AVURLAsset(url: url)
        guard try await !asset.loadTracks(withMediaType: .video).isEmpty else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 160, height: 90)
        let (image, _) = try await generator.image(at: CMTime(seconds: 0.1, preferredTimescale: 600))
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}
