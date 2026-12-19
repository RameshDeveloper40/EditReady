import AVFoundation

struct AVTimelinePlaybackService: TimelinePlaybackService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func makePlayerItem(for timeline: Timeline) async throws -> AVPlayerItem {
        let composition = try await builder.makeComposition(for: timeline)
        return AVPlayerItem(asset: composition)
    }
}
