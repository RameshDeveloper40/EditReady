import Foundation

extension EditorViewModel {
    func transcribeSelectedAsset() async -> AgentActionOutcome {
        guard let selectedAssetID, let asset = assets.first(where: { $0.id == selectedAssetID }) else {
            errorMessage = "Select a media item first."
            return .skipped("Select a media item first.")
        }
        guard !isTranscribing else {
            return .skipped("Transcription is already running.")
        }
        return await transcribe(asset)
    }

    func transcribe(_ asset: MediaAsset) async -> AgentActionOutcome {
        isTranscribing = true
        transcriptAssetID = asset.id
        defer { isTranscribing = false }
        do {
            let words = try await transcriptionService.transcribe(assetID: asset.id)
            transcripts[asset.id] = words
            await persistTranscript(words, for: asset.id)
            await loadWaveforms(for: [asset])
            return .performed
        } catch {
            present(error)
            return .skipped(error.localizedDescription)
        }
    }

    func deleteWord(assetID: UUID, wordID: UUID) async {
        guard let word = transcripts[assetID]?.first(where: { $0.id == wordID }) else { return }
        recordHistory()
        timeline.cutSource(assetID: assetID, range: word.sourceRange)
        transcripts[assetID]?.removeAll { $0.id == wordID }
        await persistTranscript(transcripts[assetID] ?? [], for: assetID)
        await persistAndRefresh()
    }

    func deleteWord(_ wordID: UUID) async {
        guard let transcriptAssetID else { return }
        await deleteWord(assetID: transcriptAssetID, wordID: wordID)
    }

    func removeFillerWords(assetID: UUID) async -> AgentActionOutcome {
        guard let words = transcripts[assetID] else {
            return .skipped("Transcribe media first.")
        }
        let fillerWords = DetectFillerWordsUseCase().execute(words: words)
        guard !fillerWords.isEmpty else {
            errorMessage = "No filler words found in this transcript."
            return .skipped("No filler words found in this transcript.")
        }
        recordHistory()
        for word in fillerWords {
            timeline.cutSource(assetID: assetID, range: word.sourceRange)
        }
        let fillerIDs = Set(fillerWords.map(\.id))
        transcripts[assetID]?.removeAll { fillerIDs.contains($0.id) }
        await persistTranscript(transcripts[assetID] ?? [], for: assetID)
        await persistAndRefresh()
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome {
        switch await transcriptAssetForCleanup() {
        case .asset(let assetID):
            return await removeFillerWords(assetID: assetID)
        case .unavailable(let reason):
            return .skipped(reason)
        }
    }

    func transcriptAssetForCleanup() async -> TranscriptCleanupTarget {
        if let transcriptAssetID {
            return .asset(transcriptAssetID)
        }
        if let asset = cleanupTargetAsset() {
            if transcripts[asset.id] != nil {
                transcriptAssetID = asset.id
                return .asset(asset.id)
            }
            switch await transcribe(asset) {
            case .performed:
                return transcriptAssetID.map { .asset($0) } ?? .unavailable("Transcribe media first.")
            case .skipped(let reason):
                return .unavailable(reason)
            case .answered:
                return .unavailable("Transcribe media first.")
            }
        }
        if let existing = assetWithLoadedTranscript() {
            transcriptAssetID = existing
            return .asset(existing)
        }
        return .unavailable("Select a media item first.")
    }

    private func assetWithLoadedTranscript() -> UUID? {
        let timelineAssetIDs = Set(timeline.clips.map(\.assetID))
        let candidates = assets.filter { transcripts[$0.id] != nil }
        if let onTimeline = candidates.first(where: { timelineAssetIDs.contains($0.id) }) {
            return onTimeline.id
        }
        return candidates.count == 1 ? candidates.first?.id : nil
    }

    private func cleanupTargetAsset() -> MediaAsset? {
        if let selectedAssetID, let asset = assets.first(where: { $0.id == selectedAssetID }) {
            return asset
        }
        if let selectedClipID,
           let clip = timeline.clips.first(where: { $0.id == selectedClipID }),
           let asset = assets.first(where: { $0.id == clip.assetID }) {
            return asset
        }
        if assets.count == 1 {
            return assets.first
        }
        return nil
    }

    var speakerRuns: [SpeakerRun] {
        GroupSpeakersUseCase().execute(words: transcriptWords)
    }

    func pause(beforeWordID wordID: UUID) -> TranscriptPause? {
        guard let assetID = transcriptAssetID,
              let words = transcripts[assetID] else { return nil }
        let pauses = DetectPausesUseCase().execute(words: words)
        return pauses.first { $0.followingWordID == wordID }
    }

    func assignSpeaker(_ speaker: String?, toWordIDs wordIDs: Set<UUID>) async {
        guard let assetID = transcriptAssetID else { return }
        recordHistory()
        let updated = AssignSpeakerUseCase().execute(
            words: transcriptWords,
            wordIDs: wordIDs,
            speaker: speaker
        )
        setTranscriptWords(updated, for: assetID)
        await persistTranscript(updated, for: assetID)
        await persistAndRefresh()
    }

    func persistTranscript(_ words: [TranscriptWord], for assetID: UUID) async {
        do {
            try await transcriptRepository.save(words, for: assetID)
        } catch {
            present(error)
        }
    }

    func loadTranscripts() async {
        do {
            transcripts = try await transcriptRepository.loadTranscripts()
        } catch {
            present(error)
        }
    }

    func seekToWord(assetID: UUID, wordID: UUID) {
        guard let word = transcripts[assetID]?.first(where: { $0.id == wordID }) else { return }
        for index in timeline.clips.indices {
            let clip = timeline.clips[index]
            guard clip.assetID == assetID, clip.sourceRange.contains(word.sourceRange.start) else { continue }
            let timelineRange = timeline.timelineRange(ofClipAt: index)
            seek(to: timelineRange.start + (word.sourceRange.start - clip.sourceRange.start))
            return
        }
    }

    func seekToWord(_ wordID: UUID) {
        guard let transcriptAssetID else { return }
        seekToWord(assetID: transcriptAssetID, wordID: wordID)
    }

    func canSeek(toWordID wordID: UUID) -> Bool {
        guard let assetID = transcriptAssetID,
              transcripts[assetID]?.contains(where: { $0.id == wordID }) ?? false else { return false }
        return timeline.clips.contains { $0.assetID == assetID }
    }

    func removePause(_ pause: TranscriptPause) async {
        guard let assetID = transcriptAssetID else { return }
        recordHistory()
        timeline.cutSource(assetID: assetID, range: pause.range)
        await persistAndRefresh()
    }

    var transcriptPauses: [TranscriptPause] {
        guard let assetID = transcriptAssetID else { return [] }
        return DetectPausesUseCase().execute(words: transcripts[assetID] ?? [])
    }

    func canRemovePause(_ pause: TranscriptPause) -> Bool {
        guard let assetID = transcriptAssetID else { return false }
        return timeline.clips.contains { $0.assetID == assetID }
    }
}
