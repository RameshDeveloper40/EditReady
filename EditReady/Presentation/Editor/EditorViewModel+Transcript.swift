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

    func assignSpeaker(_ speaker: String?, toWordIDs wordIDs: Set<UUID>) async {
        guard let transcriptAssetID,
              let words = transcripts[transcriptAssetID],
              !wordIDs.isEmpty else { return }
        let updated = AssignSpeakerUseCase().execute(words: words, wordIDs: wordIDs, speaker: speaker)
        setTranscriptWords(updated, for: transcriptAssetID)
        await persistTranscript(updated, for: transcriptAssetID)
    }

    func canSeek(toWordID wordID: UUID) -> Bool {
        guard let transcriptAssetID,
              let word = transcripts[transcriptAssetID]?.first(where: { $0.id == wordID }) else {
            return false
        }
        return timeline.clips.contains {
            $0.assetID == transcriptAssetID && $0.sourceRange.contains(word.sourceRange.start)
        }
    }

    func canRemovePause(_ pause: TranscriptPause) -> Bool {
        guard let transcriptAssetID else { return false }
        return timeline.clips.contains { clip in
            clip.assetID == transcriptAssetID
                && clip.sourceRange.start < pause.range.end
                && pause.range.start < clip.sourceRange.end
        }
    }

    func removePause(_ pause: TranscriptPause) async {
        guard let transcriptAssetID else { return }
        recordHistory()
        editTimeline { $0.cutSource(assetID: transcriptAssetID, range: pause.range) }
        await persistAndRefresh()
    }
}
