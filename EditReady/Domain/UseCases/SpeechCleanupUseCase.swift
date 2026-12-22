import Foundation

nonisolated enum SpeechCleanupKind: String, CaseIterable, Identifiable, Equatable, Sendable {
    case filler
    case pause
    case retake

    var id: String { rawValue }

    var title: String {
        switch self {
        case .filler: return "Filler words"
        case .pause: return "Pauses"
        case .retake: return "Retakes"
        }
    }
}

nonisolated enum SpeechPacing: String, CaseIterable, Identifiable, Equatable, Sendable {
    case natural
    case tight
    case relaxed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: return "Natural"
        case .tight: return "Tight"
        case .relaxed: return "Relaxed"
        }
    }

    var pauseThreshold: Double {
        switch self {
        case .natural: return 0.25
        case .tight: return 0.15
        case .relaxed: return 0.5
        }
    }

    var keptPause: Double {
        switch self {
        case .natural: return 0.25
        case .tight: return 0.15
        case .relaxed: return 0.4
        }
    }
}

nonisolated struct SpeechCleanupItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let kind: SpeechCleanupKind
    let range: TimeRange
    let label: String
    let wordIDs: [UUID]

    init(
        id: UUID = UUID(),
        kind: SpeechCleanupKind,
        range: TimeRange,
        label: String,
        wordIDs: [UUID] = []
    ) {
        self.id = id
        self.kind = kind
        self.range = range
        self.label = label
        self.wordIDs = wordIDs
    }
}

nonisolated struct SpeechCleanupPlan: Equatable, Sendable {
    var items: [SpeechCleanupItem]

    var isEmpty: Bool { items.isEmpty }

    var savedDuration: Double {
        items.reduce(0) { $0 + $1.range.duration }
    }

    func items(of kind: SpeechCleanupKind) -> [SpeechCleanupItem] {
        items.filter { $0.kind == kind }
    }
}

nonisolated struct DetectSilentRangesUseCase {
    var amplitudeThreshold: Float = 0.02
    var minimumSilence: Double = 0.4
    var keptSilence: Double = 0.15

    func execute(peaks: [Float], bucketDuration: Double) -> [TimeRange] {
        guard bucketDuration > 0, !peaks.isEmpty else { return [] }
        var ranges: [TimeRange] = []
        var silenceStart: Int?
        for (index, peak) in peaks.enumerated() {
            if peak <= amplitudeThreshold {
                if silenceStart == nil {
                    silenceStart = index
                }
            } else if let start = silenceStart {
                appendRange(from: start, to: index, into: &ranges, bucketDuration: bucketDuration)
                silenceStart = nil
            }
        }
        if let start = silenceStart {
            appendRange(from: start, to: peaks.count, into: &ranges, bucketDuration: bucketDuration)
        }
        return ranges
    }

    private func appendRange(
        from startBucket: Int,
        to endBucket: Int,
        into ranges: inout [TimeRange],
        bucketDuration: Double
    ) {
        let silenceDuration = Double(endBucket - startBucket) * bucketDuration
        guard silenceDuration > minimumSilence + keptSilence * 2 else { return }
        ranges.append(
            TimeRange(
                start: Double(startBucket) * bucketDuration + keptSilence,
                duration: silenceDuration - keptSilence * 2
            )
        )
    }
}

nonisolated struct PlanSpeechCleanupUseCase {
    var retakePhraseLength = 3
    var retakeSearchWindow = 20

    func execute(
        words: [TranscriptWord],
        pacing: SpeechPacing = .natural,
        assetDuration: Double? = nil,
        silentRanges: [TimeRange] = []
    ) -> SpeechCleanupPlan {
        let ordered = words.sorted { $0.sourceRange.start < $1.sourceRange.start }
        var items = fillerItems(in: ordered)
        items += pauseItems(in: ordered, pacing: pacing)
        items += edgePauseItems(in: ordered, pacing: pacing, assetDuration: assetDuration)
        items += retakeItems(in: ordered)
        let remainingSilence = subtracting(items.map(\.range), from: silentRanges)
        items += remainingSilence.filter { $0.duration > 0.1 }.map { range in
            SpeechCleanupItem(
                kind: .pause,
                range: range,
                label: String(format: "%.1fs audio silence", range.duration)
            )
        }
        return SpeechCleanupPlan(items: deduplicated(items))
    }

    private func subtracting(_ covered: [TimeRange], from ranges: [TimeRange]) -> [TimeRange] {
        var remaining = ranges
        for cover in covered {
            remaining = remaining.flatMap { subtract(cover, from: $0) }
        }
        return remaining
    }

    private func subtract(_ cover: TimeRange, from piece: TimeRange) -> [TimeRange] {
        guard cover.start < piece.end, piece.start < cover.end else { return [piece] }
        var result: [TimeRange] = []
        if piece.start < cover.start {
            result.append(TimeRange(start: piece.start, duration: cover.start - piece.start))
        }
        if piece.end > cover.end {
            result.append(TimeRange(start: cover.end, duration: piece.end - cover.end))
        }
        return result
    }

    private func edgePauseItems(
        in words: [TranscriptWord],
        pacing: SpeechPacing,
        assetDuration: Double?
    ) -> [SpeechCleanupItem] {
        guard let first = words.first, let last = words.last else { return [] }
        var items: [SpeechCleanupItem] = []
        let leadingSilence = first.sourceRange.start
        if leadingSilence > pacing.pauseThreshold + pacing.keptPause {
            items.append(
                SpeechCleanupItem(
                    kind: .pause,
                    range: TimeRange(start: 0, duration: leadingSilence - pacing.keptPause),
                    label: String(format: "%.1fs leading silence", leadingSilence)
                )
            )
        }
        if let assetDuration {
            let trailingSilence = assetDuration - last.sourceRange.end
            if trailingSilence > pacing.pauseThreshold + pacing.keptPause {
                items.append(
                    SpeechCleanupItem(
                        kind: .pause,
                        range: TimeRange(
                            start: last.sourceRange.end + pacing.keptPause,
                            duration: trailingSilence - pacing.keptPause
                        ),
                        label: String(format: "%.1fs trailing silence", trailingSilence)
                    )
                )
            }
        }
        return items
    }

    private func fillerItems(in words: [TranscriptWord]) -> [SpeechCleanupItem] {
        DetectFillerWordsUseCase().execute(words: words).map { word in
            SpeechCleanupItem(
                kind: .filler,
                range: word.sourceRange,
                label: "\"\(word.text)\"",
                wordIDs: [word.id]
            )
        }
    }

    private func pauseItems(in words: [TranscriptWord], pacing: SpeechPacing) -> [SpeechCleanupItem] {
        guard words.count > 1 else { return [] }
        var items: [SpeechCleanupItem] = []
        for (previous, next) in zip(words, words.dropFirst()) {
            let gap = next.sourceRange.start - previous.sourceRange.end
            guard gap > pacing.pauseThreshold else { continue }
            let cutDuration = gap - pacing.keptPause
            guard cutDuration > 0 else { continue }
            items.append(
                SpeechCleanupItem(
                    kind: .pause,
                    range: TimeRange(
                        start: previous.sourceRange.end + pacing.keptPause,
                        duration: cutDuration
                    ),
                    label: String(format: "%.1fs silence", gap)
                )
            )
        }
        return items
    }

    private func retakeItems(in words: [TranscriptWord]) -> [SpeechCleanupItem] {
        guard retakePhraseLength > 0, words.count >= retakePhraseLength * 2 else { return [] }
        let tokens = words.map { normalized($0.text) }
        var items: [SpeechCleanupItem] = []
        var index = 0
        while index + retakePhraseLength <= words.count {
            var nextStart: Int?
            let lastCandidate = min(words.count - retakePhraseLength, index + retakeSearchWindow)
            var candidate = index + retakePhraseLength
            while candidate <= lastCandidate {
                let phrase = tokens[index..<index + retakePhraseLength]
                if phrase.elementsEqual(tokens[candidate..<candidate + retakePhraseLength]) {
                    nextStart = candidate
                    break
                }
                candidate += 1
            }
            guard let nextStart else {
                index += 1
                continue
            }
            let range = TimeRange(
                start: words[index].sourceRange.start,
                duration: words[nextStart].sourceRange.start - words[index].sourceRange.start
            )
            let phrase = words[index..<index + retakePhraseLength]
                .map(\.text)
                .joined(separator: " ")
            items.append(
                SpeechCleanupItem(
                    kind: .retake,
                    range: range,
                    label: "Retake: \"\(phrase)\"",
                    wordIDs: words[index..<nextStart].map(\.id)
                )
            )
            index = nextStart
        }
        return items
    }

    private func normalized(_ text: String) -> String {
        text
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private func deduplicated(_ items: [SpeechCleanupItem]) -> [SpeechCleanupItem] {
        let ordered = items.sorted {
            if $0.range.start == $1.range.start {
                return $0.range.duration > $1.range.duration
            }
            return $0.range.start < $1.range.start
        }
        var kept: [SpeechCleanupItem] = []
        var coveredEnd = -Double.infinity
        for item in ordered {
            guard item.range.start >= coveredEnd else { continue }
            kept.append(item)
            coveredEnd = item.range.end
        }
        return kept
    }
}
