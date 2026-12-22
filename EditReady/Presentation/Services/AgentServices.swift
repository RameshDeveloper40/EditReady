import Foundation
import OSLog

nonisolated protocol AgentCommandInterpreting: Sendable {
    func interpret(prompt: String) async throws -> AgentPlan
}

nonisolated protocol AgentCommandInterpreterFactory {
    func makeInterpreter(configuration: AgentModelConfiguration) -> (any AgentCommandInterpreting)?
}

@MainActor
enum AgentCommandRunner {
    private static let logger = Logger(subsystem: "EditReady", category: "Agent")

    @discardableResult
    static func run(_ command: AgentCommand, on editor: any AgentEditorActions) async -> AgentActionOutcome {
        let outcome = await execute(command, on: editor)
        switch outcome {
        case .performed:
            logger.info("Command \(command.toolName, privacy: .public) performed.")
        case .skipped(let reason):
            logger.notice("Command \(command.toolName, privacy: .public) skipped: \(reason, privacy: .public)")
        case .answered:
            logger.info("Command \(command.toolName, privacy: .public) answered.")
        }
        return outcome
    }

    private static func execute(_ command: AgentCommand, on editor: any AgentEditorActions) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords:
            return await editor.removeFillerWordsFromTranscript()
        case .splitAtPlayhead:
            return await editor.splitAtPlayhead()
        case .deleteSelectedClip:
            return await editor.deleteSelectedClip()
        case .moveSelectedClipLeft:
            return await editor.moveSelectedClip(offset: -1)
        case .moveSelectedClipRight:
            return await editor.moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds):
            return await editor.trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds):
            return await editor.trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo:
            return await editor.undo()
        case .redo:
            return await editor.redo()
        case .showCaptions:
            return editor.setCaptionsVisible(true)
        case .hideCaptions:
            return editor.setCaptionsVisible(false)
        case .transcribeSelectedAsset:
            return await editor.transcribeSelectedAsset()
        case .inspectTimeline:
            return .answered(editor.timelineDescription())
        case .inspectMedia:
            return .answered(editor.mediaDescription())
        case .inspectTranscript:
            return .answered(editor.transcriptDescription())
        case .seekPlayhead(let seconds):
            return editor.seekPlayhead(seconds: seconds)
        case .splitAtTime(let seconds):
            return await editor.splitAt(seconds: seconds)
        case .addTitle(let text):
            return await editor.addTitle(text: text)
        case .selectClip(let index):
            return editor.selectClip(at: index)
        case .addClip(let name):
            return await editor.addClip(named: name)
        case .addAudio(let name):
            return await editor.addAudio(named: name)
        case .setTitleText(let text):
            return await editor.setTitleText(text: text)
        case .setTitleColor(let color):
            return await editor.setTitleColor(named: color)
        case .setTitleStyle(let style):
            return await editor.setTitleStyle(style: style)
        case .setClipExposure(let value):
            return await editor.setClipExposure(value: value)
        case .setClipContrast(let value):
            return await editor.setClipContrast(value: value)
        case .setClipSaturation(let value):
            return await editor.setClipSaturation(value: value)
        case .setClipTemperature(let value):
            return await editor.setClipTemperature(value: value)
        case .resetClipColor:
            return await editor.resetClipColor()
        case .markIn:
            return await editor.markIn()
        case .markOut:
            return await editor.markOut()
        case .clearRange:
            return await editor.clearRange()
        case .selectAudioClip(let track, let index):
            return editor.selectAudioClip(track: track, index: index)
        case .moveSelectedAudioClip(let seconds):
            return await editor.moveSelectedAudioClip(seconds: seconds)
        case .trimSelectedAudioClip(let edge, let seconds):
            return await editor.trimSelectedAudioClip(edge: edge, seconds: seconds)
        case .createAudioTrack:
            return await editor.createAudioTrack()
        case .deleteAudioTrack(let index):
            return await editor.deleteAudioTrack(index: index)
        case .detectScenes:
            return await editor.detectScenes()
        case .matchColorToClip(let index):
            return await editor.matchColorToClip(index: index)
        case .cleanUpSpeech(let kind, let pacing):
            return await editor.cleanUpSpeech(kind: kind, pacing: pacing)
        case .selectMedia(let index):
            return editor.selectMedia(at: index)
        case .removeMedia(let name):
            return await editor.removeMedia(named: name)
        case .deleteWord(let text):
            return await editor.deleteWordMatching(text: text)
        }
    }
}
