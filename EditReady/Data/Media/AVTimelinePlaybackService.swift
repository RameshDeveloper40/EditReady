import AVFoundation

struct AVTimelinePlaybackService: TimelinePlaybackService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize) async throws -> AVPlayerItem {
        try await makePlayerItem(for: timeline, canvas: canvas, speechRanges: [])
    }

    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize, speechRanges: [TimeRange]) async throws -> AVPlayerItem {
        let built = try await builder.makeComposition(for: timeline, speechRanges: speechRanges)
        let item = AVPlayerItem(asset: built.composition)
        item.audioMix = built.audioMix
        if let videoComposition = try await ColorVideoComposition.makeVideoComposition(
            for: built.composition,
            timeline: timeline,
            canvas: canvas,
            videoTransforms: built.videoTransforms
        ) {
            item.videoComposition = videoComposition
        }
        return item
    }
}
