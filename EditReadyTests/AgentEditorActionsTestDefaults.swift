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
    func timelineDescription() -> String { "Timeline: not stubbed." }
    func mediaDescription() -> String { "Media pool: not stubbed." }
    func transcriptDescription() -> String { "Transcript: not stubbed." }
}
