import Foundation

nonisolated struct GenerateCaptionsUseCase {
    private let maximumWordsPerCue = 8
    private let maximumCueDuration = 4.0
    private let maximumGap = 0.6

    func execute(timeline: Timeline, transcripts: [UUID: [TranscriptWord]]) -> [CaptionCue] {
        let timedWords = timedWords(for: timeline, transcripts: transcripts)
        var cues: [CaptionCue] = []
        var currentWords: [(text: String, range: TimeRange, assetID: UUID)] = []
        for word in timedWords {
            if shouldJoin(word, currentWords: currentWords) {
                currentWords.append(word)
            } else {
                appendCue(from: currentWords, to: &cues)
                currentWords = [word]
            }
        }
        appendCue(from: currentWords, to: &cues)
        return cues
    }

    private func timedWords(
        for timeline: Timeline,
        transcripts: [UUID: [TranscriptWord]]
    ) -> [(text: String, range: TimeRange, assetID: UUID)] {
        var timedWords: [(text: String, range: TimeRange, assetID: UUID)] = []
        for index in timeline.clips.indices {
            let clip = timeline.clips[index]
            let clipTimelineRange = timeline.timelineRange(ofClipAt: index)
            for word in transcripts[clip.assetID] ?? [] {
                let overlapStart = max(word.sourceRange.start, clip.sourceRange.start)
                let overlapEnd = min(word.sourceRange.end, clip.sourceRange.end)
                guard overlapStart < overlapEnd else { continue }
                let timelineStart = clipTimelineRange.start + (overlapStart - clip.sourceRange.start)
                timedWords.append(
                    (word.text, TimeRange(start: timelineStart, duration: overlapEnd - overlapStart), clip.assetID)
                )
            }
        }
        for audioClips in timeline.audioTracks {
            for clip in audioClips {
                for word in transcripts[clip.assetID] ?? [] {
                    let overlapStart = max(word.sourceRange.start, clip.sourceRange.start)
                    let overlapEnd = min(word.sourceRange.end, clip.sourceRange.end)
                    guard overlapStart < overlapEnd else { continue }
                    let timelineStart = clip.timelineStart + (overlapStart - clip.sourceRange.start)
                    timedWords.append(
                        (word.text, TimeRange(start: timelineStart, duration: overlapEnd - overlapStart), clip.assetID)
                    )
                }
            }
        }
        return timedWords.sorted { $0.range.start < $1.range.start }
    }

    private func shouldJoin(
        _ word: (text: String, range: TimeRange, assetID: UUID),
        currentWords: [(text: String, range: TimeRange, assetID: UUID)]
    ) -> Bool {
        guard let first = currentWords.first, let last = currentWords.last else { return false }
        return word.range.start - last.range.end <= maximumGap
            && currentWords.count < maximumWordsPerCue
            && word.range.end - first.range.start <= maximumCueDuration
    }

    private func appendCue(
        from words: [(text: String, range: TimeRange, assetID: UUID)],
        to cues: inout [CaptionCue]
    ) {
        guard let first = words.first, let last = words.last else { return }
        cues.append(
            CaptionCue(
                text: words.map(\.text).joined(separator: " "),
                range: TimeRange(start: first.range.start, duration: last.range.end - first.range.start),
                sourceAssetID: first.assetID
            )
        )
    }
}

nonisolated struct FormatSRTUseCase {
    func execute(_ cues: [CaptionCue]) -> String {
        cues.enumerated()
            .map { index, cue in
                "\(index + 1)\n\(Self.timestamp(cue.range.start)) --> \(Self.timestamp(cue.range.end))\n\(cue.text)\n"
            }
            .joined(separator: "\n")
    }

    private static func timestamp(_ seconds: Double) -> String {
        let totalMilliseconds = Int((max(0, seconds) * 1000).rounded())
        let hours = totalMilliseconds / 3_600_000
        let minutes = (totalMilliseconds / 60_000) % 60
        let remainingSeconds = (totalMilliseconds / 1000) % 60
        let milliseconds = totalMilliseconds % 1000
        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, remainingSeconds, milliseconds)
    }
}

nonisolated struct DetectFillerWordsUseCase {
    private let fillerWords: Set<String> = [
        "um", "uh", "erm", "ah", "like", "basically", "actually", "literally",
        "hmm", "hm", "mm", "mhm", "uhm", "eh", "err"
    ]

    func execute(words: [TranscriptWord]) -> [TranscriptWord] {
        var previousNormalized: String?
        return words.filter { word in
            let normalized = Self.normalize(word.text)
            defer { previousNormalized = normalized }
            if fillerWords.contains(normalized) {
                return true
            }
            return !normalized.isEmpty && normalized == previousNormalized
        }
    }

    nonisolated static func normalize(_ text: String) -> String {
        text.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }
}
