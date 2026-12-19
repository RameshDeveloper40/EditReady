extension EditorViewModel: AgentEditorActions {}

extension EditorViewModel {
    func currentAgentReferences() -> [AgentReference] {
        var references: [AgentReference] = []
        if let selectedClipID,
           let index = timeline.index(of: selectedClipID) {
            let clip = timeline.clips[index]
            let name = assets.first { $0.id == clip.assetID }?.name ?? "Clip"
            references.append(.clip(id: clip.id, name: name, range: timeline.timelineRange(ofClipAt: index)))
        }
        if let selectedAudioClipID,
           let audioClip = timeline.audioClip(id: selectedAudioClipID) {
            let name = assets.first { $0.id == audioClip.assetID }?.name ?? "Audio"
            references.append(.audioClip(id: audioClip.id, name: name, range: audioClip.timelineRange))
        }
        if let selectedTitleID,
           let title = timeline.title(id: selectedTitleID) {
            references.append(.title(id: title.id, name: title.headline, range: title.timelineRange))
        }
        references.append(.playhead(seconds: playheadSeconds))
        return references
    }

    func agentReference(for word: TranscriptWord) -> AgentReference {
        .transcriptWord(wordID: word.id, text: word.text, range: word.sourceRange)
    }
}
