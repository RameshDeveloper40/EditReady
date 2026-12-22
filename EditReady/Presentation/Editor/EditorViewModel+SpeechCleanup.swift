import Foundation

extension EditorViewModel {
    func prepareSpeechCleanup(pacing: SpeechPacing = .natural) -> SpeechCleanupPlan? {
        guard let transcriptAssetID else {
            presentNotice("Transcribe media first.")
            return nil
        }
        let words = transcripts[transcriptAssetID] ?? []
        guard !words.isEmpty else {
            presentNotice("Transcribe media first.")
            return nil
        }
        let assetDuration = assets.first { $0.id == transcriptAssetID }?.duration
        let plan = PlanSpeechCleanupUseCase().execute(
            words: words,
            pacing: pacing,
            assetDuration: assetDuration,
            silentRanges: audioSilentRanges(for: transcriptAssetID, assetDuration: assetDuration)
        )
        guard !plan.isEmpty else {
            presentNotice("No filler words, long pauses or retakes found.")
            return nil
        }
        pendingSpeechCleanupPlan = plan
        return plan
    }

    func cancelSpeechCleanup() {
        pendingSpeechCleanupPlan = nil
    }

    private func audioSilentRanges(for assetID: UUID, assetDuration: Double?) -> [TimeRange] {
        guard let assetDuration, assetDuration > 0,
              let peaks = waveforms[assetID], !peaks.isEmpty else { return [] }
        return DetectSilentRangesUseCase().execute(
            peaks: peaks,
            bucketDuration: assetDuration / Double(peaks.count)
        )
    }

    @discardableResult
    func applySpeechCleanup(itemIDs: Set<UUID>) async -> AgentActionOutcome {
        guard let assetID = transcriptAssetID, let plan = pendingSpeechCleanupPlan else {
            return .skipped("Nothing to clean.")
        }
        let selected = plan.items.filter { itemIDs.contains($0.id) }
        guard !selected.isEmpty else {
            return .skipped("Select at least one item to clean.")
        }

        var cleaned = timeline
        var appliedItems: [SpeechCleanupItem] = []
        for item in selected {
            let before = cleaned
            cleaned.cutSource(assetID: assetID, range: item.range)
            if cleaned != before {
                appliedItems.append(item)
            }
        }
        guard !appliedItems.isEmpty else {
            pendingSpeechCleanupPlan = nil
            presentNotice("Nothing to clean on the timeline for this transcript.")
            return .skipped("Nothing to clean on the timeline for this transcript.")
        }

        recordHistory()
        editTimeline { $0 = cleaned }
        let removedWordIDs = Set(appliedItems.flatMap(\.wordIDs))
        var remainingWords = transcripts[assetID] ?? []
        remainingWords.removeAll { removedWordIDs.contains($0.id) }
        setTranscriptWords(remainingWords, for: assetID)
        await persistTranscript(remainingWords, for: assetID)
        await persistAndRefresh()
        pendingSpeechCleanupPlan = nil
        return .performed
    }

    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome {
        switch await transcriptAssetForCleanup() {
        case .unavailable(let reason):
            return .skipped(reason)
        case .asset:
            break
        }
        guard let plan = prepareSpeechCleanup(pacing: pacing) else {
            return .skipped("No filler words, long pauses or retakes found.")
        }
        let items = kind.map { requestedKind in
            plan.items.filter { $0.kind == requestedKind }
        } ?? plan.items
        guard !items.isEmpty else {
            cancelSpeechCleanup()
            return .skipped("Nothing of that kind to clean.")
        }
        return await applySpeechCleanup(itemIDs: Set(items.map(\.id)))
    }

    func deleteWordMatching(text: String) async -> AgentActionOutcome {
        let target = DetectFillerWordsUseCase.normalize(text)
        guard !target.isEmpty else {
            return .skipped("The word is empty.")
        }
        guard case .asset(let assetID) = await transcriptAssetForCleanup() else {
            return .skipped("Transcribe media first.")
        }
        let matches = (transcripts[assetID] ?? []).filter {
            DetectFillerWordsUseCase.normalize($0.text) == target
        }
        guard !matches.isEmpty else {
            return .skipped("No \"\(text)\" in the transcript.")
        }
        recordHistory()
        let ranges = matches.map(\.sourceRange)
        editTimeline { timeline in
            for range in ranges {
                timeline.cutSource(assetID: assetID, range: range)
            }
        }
        let removedWordIDs = Set(matches.map(\.id))
        var remainingWords = transcripts[assetID] ?? []
        remainingWords.removeAll { removedWordIDs.contains($0.id) }
        setTranscriptWords(remainingWords, for: assetID)
        await persistTranscript(remainingWords, for: assetID)
        await persistAndRefresh()
        return .performed
    }
}
