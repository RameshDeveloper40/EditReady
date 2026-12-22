import Foundation

extension EditorViewModel {
    func prepareSpeechCleanup() -> SpeechCleanupPlan? {
        guard let transcriptAssetID else {
            presentNotice("Transcribe media first.")
            return nil
        }
        let words = transcripts[transcriptAssetID] ?? []
        guard !words.isEmpty else {
            presentNotice("Transcribe media first.")
            return nil
        }
        let plan = PlanSpeechCleanupUseCase().execute(words: words)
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
        for item in selected {
            cleaned.cutSource(assetID: assetID, range: item.range)
        }
        guard cleaned != timeline else {
            pendingSpeechCleanupPlan = nil
            presentNotice("Nothing to clean on the timeline for this transcript.")
            return .skipped("Nothing to clean on the timeline for this transcript.")
        }

        recordHistory()
        editTimeline { $0 = cleaned }
        let removedWordIDs = Set(selected.flatMap(\.wordIDs))
        var remainingWords = transcripts[assetID] ?? []
        remainingWords.removeAll { removedWordIDs.contains($0.id) }
        setTranscriptWords(remainingWords, for: assetID)
        await persistTranscript(remainingWords, for: assetID)
        await persistAndRefresh()
        pendingSpeechCleanupPlan = nil
        return .performed
    }

    func cleanUpSpeech(kind: SpeechCleanupKind?) async -> AgentActionOutcome {
        guard let assetID = transcriptAssetID,
              let words = transcripts[assetID],
              !words.isEmpty else {
            return .skipped("Transcribe media first.")
        }
        guard let plan = prepareSpeechCleanup() else {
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
}
