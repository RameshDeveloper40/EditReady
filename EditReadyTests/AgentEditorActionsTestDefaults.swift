import Foundation
@testable import EditReady

extension AgentEditorActions {
    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        .skipped("Not stubbed.")
    }
    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }
    func timelineDescription() -> String { "Timeline: not stubbed." }
    func mediaDescription() -> String { "Media pool: not stubbed." }
    func transcriptDescription() -> String { "Transcript: not stubbed." }
    func setPendingEditPreview(plan: AgentPlan?) {
        _ = plan
    }
}
