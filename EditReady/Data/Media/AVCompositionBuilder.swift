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

nonisolated struct BuiltComposition {
    let composition: AVMutableComposition
    let videoTransforms: [ClipVideoTransform]
    let audioMix: AVAudioMix?
}

struct AVCompositionBuilder {
    let mediaLibrary: any MediaLibraryRepository

    private static let microFadeSeconds = 0.02

    func makeComposition(for timeline: Timeline, speechRanges: [TimeRange] = []) async throws -> BuiltComposition {
        let composition = AVMutableComposition()
        var videoTrack: AVMutableCompositionTrack?
        var audioTrack: AVMutableCompositionTrack?
        var videoTransforms: [ClipVideoTransform] = []
        var mainAudioRanges: [(start: CMTime, duration: CMTime)] = []
        var extraAudioRanges: [(track: AVMutableCompositionTrack, ranges: [(start: CMTime, duration: CMTime, duckingSegments: [DuckingSegment], duckingFadeSeconds: Double)])] = []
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
            async let videoTracks = try? asset.loadTracks(withMediaType: .video)
            async let audioTracks = try? asset.loadTracks(withMediaType: .audio)
            if let track = try await videoTracks?.first {
                if videoTrack == nil {
                    videoTrack = composition.addMutableTrack(
                        withMediaType: .video,
                        preferredTrackID: kCMPersistentTrackID_Invalid
                    )
                }
                videoTransforms.append(
                    ClipVideoTransform(
                        range: TimeRange(start: cursor.seconds, duration: sourceRange.duration.seconds),
                        preferredTransform: try await track.load(.preferredTransform),
                        naturalSize: try await track.load(.naturalSize)
                    )
                )
                try videoTrack?.insertTimeRange(sourceRange, of: track, at: cursor)
            }
            if let track = try await audioTracks?.first {
                if audioTrack == nil {
                    audioTrack = composition.addMutableTrack(
                        withMediaType: .audio,
                        preferredTrackID: kCMPersistentTrackID_Invalid
                    )
                }
                try audioTrack?.insertTimeRange(sourceRange, of: track, at: cursor)
                mainAudioRanges.append((start: cursor, duration: sourceRange.duration))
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
            if let compositionAudioTrack {
                extraAudioRanges.append((compositionAudioTrack, audioTrackClips.map { clip in
                    let duckingSegments = clip.ducking.map {
                        ComputeDuckingUseCase().execute(
                            speechRanges: speechRanges,
                            clipRange: clip.timelineRange,
                            settings: $0
                        )
                    } ?? []
                    return (
                        start: clip.timelineStart.cmTime,
                        duration: clip.sourceRange.duration.cmTime,
                        duckingSegments: duckingSegments,
                        duckingFadeSeconds: clip.ducking?.fadeSeconds ?? 0
                    )
                }))
            }
        }
        let audioMix = Self.makeAudioMix(
            mainTrack: audioTrack,
            mainRanges: mainAudioRanges,
            extraRanges: extraAudioRanges
        )
        return BuiltComposition(
            composition: composition,
            videoTransforms: videoTransforms,
            audioMix: audioMix
        )
    }

    private static func makeAudioMix(
        mainTrack: AVMutableCompositionTrack?,
        mainRanges: [(start: CMTime, duration: CMTime)],
        extraRanges: [(track: AVMutableCompositionTrack, ranges: [(start: CMTime, duration: CMTime, duckingSegments: [DuckingSegment], duckingFadeSeconds: Double)])]
    ) -> AVAudioMix? {
        var inputParameters: [AVMutableAudioMixInputParameters] = []
        if let mainTrack, !mainRanges.isEmpty {
            let parameters = AVMutableAudioMixInputParameters(track: mainTrack)
            for range in mainRanges {
                addMicroFades(to: parameters, start: range.start, duration: range.duration)
            }
            inputParameters.append(parameters)
        }
        for entry in extraRanges where !entry.ranges.isEmpty {
            let parameters = AVMutableAudioMixInputParameters(track: entry.track)
            for range in entry.ranges {
                if range.duckingSegments.isEmpty {
                    addMicroFades(to: parameters, start: range.start, duration: range.duration)
                } else {
                    addDuckingRamps(
                        to: parameters,
                        segments: range.duckingSegments,
                        fadeSeconds: range.duckingFadeSeconds
                    )
                }
            }
            inputParameters.append(parameters)
        }
        guard !inputParameters.isEmpty else { return nil }
        let mix = AVMutableAudioMix()
        mix.inputParameters = inputParameters
        return mix
    }

    private static func addMicroFades(
        to parameters: AVMutableAudioMixInputParameters,
        start: CMTime,
        duration: CMTime
    ) {
        let fadeSeconds = min(microFadeSeconds, duration.seconds / 4)
        guard fadeSeconds > 0 else { return }
        let fade = CMTime(seconds: fadeSeconds, preferredTimescale: 600)
        parameters.setVolumeRamp(
            fromStartVolume: 0,
            toEndVolume: 1,
            timeRange: CMTimeRange(start: start, duration: fade)
        )
        parameters.setVolumeRamp(
            fromStartVolume: 1,
            toEndVolume: 0,
            timeRange: CMTimeRange(start: start + duration - fade, duration: fade)
        )
    }

    private static func addDuckingRamps(
        to parameters: AVMutableAudioMixInputParameters,
        segments: [DuckingSegment],
        fadeSeconds: Double
    ) {
        guard !segments.isEmpty else { return }
        let boundaryDurations = (0..<segments.count - 1).map { index in
            min(fadeSeconds, segments[index].duration, segments[index + 1].duration)
        }
        for (index, segment) in segments.enumerated() {
            let edgeFade = min(microFadeSeconds, segment.duration / 4)
            let leadBoundary = index > 0 ? boundaryDurations[index - 1] / 2 : 0
            let trailBoundary = index < boundaryDurations.count ? boundaryDurations[index] / 2 : 0
            let holdStart = segment.start + leadBoundary + (index == 0 ? edgeFade : 0)
            let holdEnd = segment.end - trailBoundary - (index == segments.count - 1 ? edgeFade : 0)
            let volume = Float(segment.volume)
            if index == 0, edgeFade > 0 {
                setRamp(to: parameters, from: 0, to: volume, start: segment.start, duration: edgeFade)
            }
            if holdEnd > holdStart {
                setRamp(to: parameters, from: volume, to: volume, start: holdStart, duration: holdEnd - holdStart)
            }
            if index == segments.count - 1, edgeFade > 0 {
                setRamp(to: parameters, from: volume, to: 0, start: segment.end - edgeFade, duration: edgeFade)
            }
            if index < boundaryDurations.count {
                let rampDuration = boundaryDurations[index]
                if rampDuration > 0 {
                    setRamp(
                        to: parameters,
                        from: volume,
                        to: Float(segments[index + 1].volume),
                        start: segment.end - rampDuration / 2,
                        duration: rampDuration
                    )
                }
            }
        }
    }

    private static func setRamp(
        to parameters: AVMutableAudioMixInputParameters,
        from startVolume: Float,
        to endVolume: Float,
        start: Double,
        duration: Double
    ) {
        guard duration > 0 else { return }
        parameters.setVolumeRamp(
            fromStartVolume: startVolume,
            toEndVolume: endVolume,
            timeRange: CMTimeRange(start: start.cmTime, duration: duration.cmTime)
        )
    }
}

private extension Double {
    var cmTime: CMTime {
        CMTime(seconds: self, preferredTimescale: 600)
    }
}
