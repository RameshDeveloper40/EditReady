import Foundation

nonisolated struct TranscriptPause: Identifiable, Equatable, Sendable {
    let id: UUID
    let range: TimeRange
    let followingWordID: UUID

    init(id: UUID = UUID(), range: TimeRange, followingWordID: UUID) {
        self.id = id
        self.range = range
        self.followingWordID = followingWordID
    }
}

nonisolated struct DetectPausesUseCase {
    static let minimumPauseDuration = 0.35

    func execute(words: [TranscriptWord]) -> [TranscriptPause] {
        let sortedWords = words.sorted { $0.sourceRange.start < $1.sourceRange.start }
        var pauses: [TranscriptPause] = []
        for (previous, next) in zip(sortedWords, sortedWords.dropFirst()) {
            let gapDuration = next.sourceRange.start - previous.sourceRange.end
            guard gapDuration >= Self.minimumPauseDuration else { continue }
            pauses.append(
                TranscriptPause(
                    range: TimeRange(start: previous.sourceRange.end, duration: gapDuration),
                    followingWordID: next.id
                )
            )
        }
        return pauses
    }
}

nonisolated struct SpeakerRun: Identifiable, Equatable, Sendable {
    let id: UUID
    let speaker: String?
    let wordIDs: [UUID]
}

nonisolated struct GroupSpeakersUseCase {
    func execute(words: [TranscriptWord]) -> [SpeakerRun] {
        var runs: [SpeakerRun] = []
        for word in words {
            if let last = runs.last, last.speaker == word.speaker {
                runs[runs.count - 1] = SpeakerRun(
                    id: last.id,
                    speaker: last.speaker,
                    wordIDs: last.wordIDs + [word.id]
                )
            } else {
                runs.append(SpeakerRun(id: word.id, speaker: word.speaker, wordIDs: [word.id]))
            }
        }
        return runs
    }
}

nonisolated struct AssignSpeakerUseCase {
    func execute(words: [TranscriptWord], wordIDs: Set<UUID>, speaker: String?) -> [TranscriptWord] {
        let trimmedLabel = speaker?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedLabel = (trimmedLabel?.isEmpty ?? true) ? nil : trimmedLabel
        return words.map { word in
            guard wordIDs.contains(word.id) else { return word }
            var updated = word
            updated.speaker = normalizedLabel
            return updated
        }
    }
}
