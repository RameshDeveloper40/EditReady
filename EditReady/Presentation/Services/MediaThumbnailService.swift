import AppKit

@MainActor
protocol MediaThumbnailService {
    func thumbnail(for assetID: UUID) async throws -> NSImage?
}
