import Foundation

@MainActor
protocol AgentEditorActions {
    func removeFillerWordsFromTranscript() async -> AgentActionOutcome
    func splitAtPlayhead() async -> AgentActionOutcome
    func deleteSelectedClip() async -> AgentActionOutcome
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome
    func undo() async -> AgentActionOutcome
    func redo() async -> AgentActionOutcome
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome
    func transcribeSelectedAsset() async -> AgentActionOutcome
    func seekPlayhead(seconds: Double) -> AgentActionOutcome
    func splitAt(seconds: Double) async -> AgentActionOutcome
    func addTitle(text: String) async -> AgentActionOutcome
    func selectClip(at index: Int) -> AgentActionOutcome
    func addClip(named name: String) async -> AgentActionOutcome
    func addAudio(named name: String) async -> AgentActionOutcome
    func setTitleText(text: String) async -> AgentActionOutcome
    func setTitleColor(named color: TitleColor) async -> AgentActionOutcome
    func setTitleStyle(style: MotionGraphicsStyle) async -> AgentActionOutcome
    func setClipExposure(value: Double) async -> AgentActionOutcome
    func setClipContrast(value: Double) async -> AgentActionOutcome
    func setClipSaturation(value: Double) async -> AgentActionOutcome
    func setClipTemperature(value: Double) async -> AgentActionOutcome
    func resetClipColor() async -> AgentActionOutcome
    func markIn() async -> AgentActionOutcome
    func markOut() async -> AgentActionOutcome
    func clearRange() async -> AgentActionOutcome
    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome
    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome
    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome
    func createAudioTrack() async -> AgentActionOutcome
    func deleteAudioTrack(index: Int) async -> AgentActionOutcome
    func detectScenes() async -> AgentActionOutcome
    func matchColorToClip(index: Int) async -> AgentActionOutcome
    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome
    func selectMedia(at index: Int) -> AgentActionOutcome
    func removeMedia(named name: String) async -> AgentActionOutcome
    func deleteWordMatching(text: String) async -> AgentActionOutcome
    func importMedia(from urls: [URL]) async -> [MediaAsset]
    func timelineDescription() -> String
    func mediaDescription() -> String
    func transcriptDescription() -> String
}
