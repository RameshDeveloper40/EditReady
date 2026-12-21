import Foundation
@testable import EditReady

extension AgentEditorActions {
    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }
    func seekPlayhead(seconds: Double) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func splitAt(seconds: Double) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func addTitle(text: String) async -> AgentActionOutcome { .skipped("Not stubbed.") }
    func selectClip(at index: Int) -> AgentActionOutcome { .skipped("Not stubbed.") }
    func timelineDescription() -> String { "Timeline: not stubbed." }
    func mediaDescription() -> String { "Media pool: not stubbed." }
    func transcriptDescription() -> String { "Transcript: not stubbed." }
}
