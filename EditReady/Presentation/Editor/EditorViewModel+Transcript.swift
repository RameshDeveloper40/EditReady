import Foundation

extension EditorViewModel {
    var transcriptPauses: [TranscriptPause] {
        guard let transcriptAssetID else { return [] }
        return DetectPausesUseCase().execute(words: transcripts[transcriptAssetID] ?? [])
    }

    var speakerRuns: [SpeakerRun] {
        GroupSpeakersUseCase().execute(words: transcriptWords)
    }

    func pause(beforeWordID wordID: UUID) -> TranscriptPause? {
        transcriptPauses.first { $0.followingWordID == wordID }
    }

    func assignSpeaker(_ speaker: String?, toWordIDs wordIDs: Set<UUID>) {
        guard let transcriptAssetID,
              let words = transcripts[transcriptAssetID],
              !wordIDs.isEmpty else { return }
        setTranscriptWords(
            AssignSpeakerUseCase().execute(words: words, wordIDs: wordIDs, speaker: speaker),
            for: transcriptAssetID
        )
    }

    func removePause(_ pause: TranscriptPause) async {
        guard let transcriptAssetID else { return }
        recordHistory()
        editTimeline { $0.cutSource(assetID: transcriptAssetID, range: pause.range) }
        await persistAndRefresh()
    }
}
