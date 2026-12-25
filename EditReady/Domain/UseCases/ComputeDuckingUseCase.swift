import Foundation

nonisolated struct ComputeDuckingUseCase {
    func execute(
        speechRanges: [TimeRange],
        clipRange: TimeRange,
        settings: AudioDuckingSettings
    ) -> [DuckingSegment] {
        guard clipRange.duration > 0 else { return [] }
        let fullVolumeSegment = DuckingSegment(
            start: clipRange.start, duration: clipRange.duration, volume: 1
        )
        guard settings.isEnabled else { return [fullVolumeSegment] }

        let clippedSpeech = mergedSpeechRanges(speechRanges, within: clipRange)
        guard !clippedSpeech.isEmpty else { return [fullVolumeSegment] }

        var segments: [DuckingSegment] = []
        var cursor = clipRange.start
        for speechRange in clippedSpeech {
            if speechRange.start > cursor {
                segments.append(DuckingSegment(
                    start: cursor, duration: speechRange.start - cursor, volume: 1
                ))
            }
            segments.append(DuckingSegment(
                start: speechRange.start,
                duration: speechRange.duration,
                volume: settings.duckedVolume
            ))
            cursor = speechRange.end
        }
        if cursor < clipRange.end {
            segments.append(DuckingSegment(
                start: cursor, duration: clipRange.end - cursor, volume: 1
            ))
        }
        return segments
    }

    private func mergedSpeechRanges(_ ranges: [TimeRange], within clipRange: TimeRange) -> [TimeRange] {
        let clipped = ranges.compactMap { range -> TimeRange? in
            let start = max(range.start, clipRange.start)
            let end = min(range.end, clipRange.end)
            guard end > start else { return nil }
            return TimeRange(start: start, duration: end - start)
        }.sorted { $0.start < $1.start }

        var merged: [TimeRange] = []
        for range in clipped {
            if let last = merged.last, range.start <= last.end {
                let end = max(last.end, range.end)
                merged[merged.count - 1] = TimeRange(start: last.start, duration: end - last.start)
            } else {
                merged.append(range)
            }
        }
        return merged
    }
}
