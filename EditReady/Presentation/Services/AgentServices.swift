import Foundation

nonisolated protocol AgentCommandInterpreting: Sendable {
    func interpret(prompt: String) async throws -> AgentPlan
}

nonisolated protocol AgentCommandInterpreterFactory {
    func makeInterpreter(configuration: AgentModelConfiguration) -> (any AgentCommandInterpreting)?
}

@MainActor
enum AgentCommandRunner {
    static func run(_ command: AgentCommand, on editor: any AgentEditorActions) async {
        switch command {
        case .removeFillerWords:
            await editor.removeFillerWordsFromTranscript()
        case .splitAtPlayhead:
            await editor.splitAtPlayhead()
        case .deleteSelectedClip:
            await editor.deleteSelectedClip()
        case .moveSelectedClipLeft:
            await editor.moveSelectedClip(offset: -1)
        case .moveSelectedClipRight:
            await editor.moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds):
            await editor.trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds):
            await editor.trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo:
            await editor.undo()
        case .redo:
            await editor.redo()
        case .showCaptions:
            editor.setCaptionsVisible(true)
        case .hideCaptions:
            editor.setCaptionsVisible(false)
        case .transcribeSelectedAsset:
            await editor.transcribeSelectedAsset()
        }
    }
}
