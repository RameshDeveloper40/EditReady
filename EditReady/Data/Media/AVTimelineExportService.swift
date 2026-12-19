import AVFoundation
import Foundation

struct AVTimelineExportService: TimelineExportService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func export(timeline: Timeline, to url: URL) async throws -> URL {
        let composition = try await builder.makeComposition(for: timeline)
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw MediaCompositionError.exportUnavailable
        }
        let fileType: AVFileType = session.supportedFileTypes.contains(.mp4) ? .mp4 : .mov
        let outputURL = url.deletingPathExtension().appendingPathExtension(fileType == .mp4 ? "mp4" : "mov")
        try await session.export(to: outputURL, as: fileType)
        return outputURL
    }
}
