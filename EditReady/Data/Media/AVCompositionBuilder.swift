import AVFoundation

enum MediaCompositionError: LocalizedError {
    case exportUnavailable

    var errorDescription: String? {
        switch self {
        case .exportUnavailable:
            return "The timeline could not be prepared for export."
        }
    }
}

struct AVCompositionBuilder {
    let mediaLibrary: any MediaLibraryRepository

    func makeComposition(for timeline: Timeline) async throws -> AVMutableComposition {
        let composition = AVMutableComposition()
        var videoTrack: AVMutableCompositionTrack?
        var audioTrack: AVMutableCompositionTrack?
        var cursor = CMTime.zero
        for clip in timeline.clips {
            let url = try await mediaLibrary.url(for: clip.assetID)
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            let asset = AVURLAsset(url: url)
            let sourceRange = CMTimeRange(
                start: clip.sourceRange.start.cmTime,
                duration: clip.sourceRange.duration.cmTime
            )
            if let track = try await asset.loadTracks(withMediaType: .video).first {
                if videoTrack == nil {
                    videoTrack = composition.addMutableTrack(
                        withMediaType: .video,
                        preferredTrackID: kCMPersistentTrackID_Invalid
                    )
                    videoTrack?.preferredTransform = try await track.load(.preferredTransform)
                }
                try videoTrack?.insertTimeRange(sourceRange, of: track, at: cursor)
            }
            if let track = try await asset.loadTracks(withMediaType: .audio).first {
                if audioTrack == nil {
                    audioTrack = composition.addMutableTrack(
                        withMediaType: .audio,
                        preferredTrackID: kCMPersistentTrackID_Invalid
                    )
                }
                try audioTrack?.insertTimeRange(sourceRange, of: track, at: cursor)
            }
            cursor = cursor + sourceRange.duration
        }
        for audioTrackClips in timeline.audioTracks where !audioTrackClips.isEmpty {
            let compositionAudioTrack = composition.addMutableTrack(
                withMediaType: .audio,
                preferredTrackID: kCMPersistentTrackID_Invalid
            )
            for clip in audioTrackClips {
                let url = try await mediaLibrary.url(for: clip.assetID)
                let didAccess = url.startAccessingSecurityScopedResource()
                defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
                let asset = AVURLAsset(url: url)
                guard let track = try await asset.loadTracks(withMediaType: .audio).first else { continue }
                let sourceRange = CMTimeRange(
                    start: clip.sourceRange.start.cmTime,
                    duration: clip.sourceRange.duration.cmTime
                )
                try compositionAudioTrack?.insertTimeRange(
                    sourceRange,
                    of: track,
                    at: clip.timelineStart.cmTime
                )
            }
        }
        return composition
    }
}

private extension Double {
    var cmTime: CMTime {
        CMTime(seconds: self, preferredTimescale: 600)
    }
}
