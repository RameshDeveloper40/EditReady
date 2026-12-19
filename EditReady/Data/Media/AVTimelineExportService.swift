import AVFoundation
import Foundation

struct AVTimelineExportService: TimelineExportService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func export(timeline: Timeline, captions: [CaptionCue], to url: URL) async throws -> URL {
        let composition = try await builder.makeComposition(for: timeline)
        guard let session = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw MediaCompositionError.exportUnavailable
        }
        if !captions.isEmpty || !timeline.titles.isEmpty {
            let baseVideoComposition = try await AVVideoComposition.videoComposition(withPropertiesOf: composition)
            var configuration = AVVideoComposition.Configuration()
            configuration.renderSize = baseVideoComposition.renderSize
            configuration.frameDuration = baseVideoComposition.frameDuration
            configuration.instructions = baseVideoComposition.instructions
            configuration.animationTool = TimelineOverlayAnimation.makeTool(
                captions: captions,
                titles: timeline.titles,
                renderSize: baseVideoComposition.renderSize,
                totalDuration: composition.duration.seconds
            )
            session.videoComposition = AVVideoComposition(configuration: configuration)
        }
        let fileType: AVFileType = session.supportedFileTypes.contains(.mp4) ? .mp4 : .mov
        let outputURL = url.deletingPathExtension().appendingPathExtension(fileType == .mp4 ? "mp4" : "mov")
        try await session.export(to: outputURL, as: fileType)
        return outputURL
    }
}
