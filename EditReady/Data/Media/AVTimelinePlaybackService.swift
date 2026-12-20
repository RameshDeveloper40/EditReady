import AVFoundation

struct AVTimelinePlaybackService: TimelinePlaybackService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize) async throws -> AVPlayerItem {
        let composition = try await builder.makeComposition(for: timeline)
        let item = AVPlayerItem(asset: composition)
        if let videoComposition = try await ColorVideoComposition.makeVideoComposition(
            for: composition,
            timeline: timeline,
            canvas: canvas
        ) {
            item.videoComposition = videoComposition
        }
        return item
    }
}
