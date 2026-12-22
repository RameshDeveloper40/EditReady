import Foundation
@testable import EditReady

extension AgentEditorActions {
    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }
    func seekPlayhead(seconds: Double) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func splitAt(seconds: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func addTitle(text: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func selectClip(at index: Int) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func addClip(named name: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func addAudio(named name: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setTitleText(text: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setTitleColor(named color: TitleColor) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setTitleStyle(style: MotionGraphicsStyle) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setClipExposure(value: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setClipContrast(value: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setClipSaturation(value: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func setClipTemperature(value: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func resetClipColor() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func markIn() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func markOut() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func clearRange() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func createAudioTrack() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func deleteAudioTrack(index: Int) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func detectScenes() async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func matchColorToClip(index: Int) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func selectMedia(at index: Int) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func removeMedia(named name: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func deleteWordMatching(text: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func timelineDescription() -> String { "Timeline: not stubbed." }
    func mediaDescription() -> String { "Media pool: not stubbed." }
    func transcriptDescription() -> String { "Transcript: not stubbed." }
}
