import Foundation

@MainActor
protocol AgentEditorActions {
    func perform(_ command: AgentCommand) async -> AgentActionOutcome
    func importMedia(from urls: [URL]) async -> [MediaAsset]
    func timelineDescription() -> String
    func mediaDescription() -> String
    func transcriptDescription() -> String
    func setPendingEditPreview(plan: AgentPlan?)
}
