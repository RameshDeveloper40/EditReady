import Foundation
import Speech

enum TranscriptWordExtractor {
    static func words(from text: AttributedString) -> [TranscriptWord] {
        var words: [TranscriptWord] = []
        for run in text.runs {
            guard let timeRange = run.audioTimeRange else { continue }
            let word = String(text[run.range].characters)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else { continue }
            words.append(
                TranscriptWord(
                    text: word,
                    sourceRange: TimeRange(
                        start: timeRange.start.seconds,
                        duration: timeRange.duration.seconds
                    )
                )
            )
        }
        return words
    }
}
