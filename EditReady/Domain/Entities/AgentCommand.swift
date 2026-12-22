import Foundation

nonisolated enum AgentCommand: Equatable, Sendable {
    case removeFillerWords
    case splitAtPlayhead
    case deleteSelectedClip
    case moveSelectedClipLeft
    case moveSelectedClipRight
    case trimSelectedLeading(seconds: Double)
    case trimSelectedTrailing(seconds: Double)
    case undo
    case redo
    case showCaptions
    case hideCaptions
    case transcribeSelectedAsset
    case inspectTimeline
    case inspectMedia
    case inspectTranscript
    case seekPlayhead(seconds: Double)
    case splitAtTime(seconds: Double)
    case addTitle(text: String)
    case selectClip(index: Int)
    case addClip(named: String)
    case addAudio(named: String)
    case setTitleText(text: String)
    case setTitleColor(color: TitleColor)
    case setTitleStyle(style: MotionGraphicsStyle)
    case setClipExposure(value: Double)
    case setClipContrast(value: Double)
    case setClipSaturation(value: Double)
    case setClipTemperature(value: Double)
    case resetClipColor
    case markIn
    case markOut
    case clearRange
    case selectAudioClip(track: Int, index: Int)
    case moveSelectedAudioClip(seconds: Double)
    case trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double)
    case createAudioTrack
    case deleteAudioTrack(index: Int)
    case detectScenes
    case matchColorToClip(index: Int)
    case cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing)
    case selectMedia(index: Int)
    case removeMedia(named: String)
    case deleteWord(text: String)
}

nonisolated enum AgentActionOutcome: Equatable, Sendable {
    case performed
    case skipped(String)
    case answered(String)
}

nonisolated enum AgentActionCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case inspection
    case editing
    case captions
    case transcription
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inspection: return "Project Inspection"
        case .editing: return "Editing"
        case .captions: return "Captions"
        case .transcription: return "Transcription"
        case .history: return "Undo and Redo"
        }
    }
}

extension AgentCommand {
    nonisolated var category: AgentActionCategory {
        switch self {
        case .inspectTimeline, .inspectMedia, .inspectTranscript:
            return .inspection
        case .removeFillerWords, .splitAtPlayhead, .deleteSelectedClip, .moveSelectedClipLeft,
             .moveSelectedClipRight, .trimSelectedLeading, .trimSelectedTrailing,
             .seekPlayhead, .splitAtTime, .addTitle, .selectClip, .addClip, .addAudio,
             .setTitleText, .setTitleColor, .setTitleStyle,
             .setClipExposure, .setClipContrast, .setClipSaturation, .setClipTemperature,
             .resetClipColor, .markIn, .markOut, .clearRange,
             .selectAudioClip, .moveSelectedAudioClip, .trimSelectedAudioClip,
             .createAudioTrack, .deleteAudioTrack, .detectScenes, .matchColorToClip,
             .cleanUpSpeech, .selectMedia, .removeMedia, .deleteWord:
            return .editing
        case .showCaptions, .hideCaptions:
            return .captions
        case .transcribeSelectedAsset:
            return .transcription
        case .undo, .redo:
            return .history
        }
    }

    nonisolated var toolName: String {
        switch self {
        case .removeFillerWords: return "removeFillerWords"
        case .splitAtPlayhead: return "splitAtPlayhead"
        case .deleteSelectedClip: return "deleteSelectedClip"
        case .moveSelectedClipLeft: return "moveSelectedClipLeft"
        case .moveSelectedClipRight: return "moveSelectedClipRight"
        case .trimSelectedLeading: return "trimSelectedLeading"
        case .trimSelectedTrailing: return "trimSelectedTrailing"
        case .undo: return "undo"
        case .redo: return "redo"
        case .showCaptions: return "showCaptions"
        case .hideCaptions: return "hideCaptions"
        case .transcribeSelectedAsset: return "transcribeSelectedAsset"
        case .inspectTimeline: return "inspectTimeline"
        case .inspectMedia: return "inspectMedia"
        case .inspectTranscript: return "inspectTranscript"
        case .seekPlayhead: return "seekPlayhead"
        case .splitAtTime: return "splitAtTime"
        case .addTitle: return "addTitle"
        case .selectClip: return "selectClip"
        case .addClip: return "addClip"
        case .addAudio: return "addAudio"
        case .setTitleText: return "setTitleText"
        case .setTitleColor: return "setTitleColor"
        case .setTitleStyle: return "setTitleStyle"
        case .setClipExposure: return "setClipExposure"
        case .setClipContrast: return "setClipContrast"
        case .setClipSaturation: return "setClipSaturation"
        case .setClipTemperature: return "setClipTemperature"
        case .resetClipColor: return "resetClipColor"
        case .markIn: return "markIn"
        case .markOut: return "markOut"
        case .clearRange: return "clearRange"
        case .selectAudioClip: return "selectAudioClip"
        case .moveSelectedAudioClip: return "moveSelectedAudioClip"
        case .trimSelectedAudioClip: return "trimSelectedAudioClip"
        case .createAudioTrack: return "createAudioTrack"
        case .deleteAudioTrack: return "deleteAudioTrack"
        case .detectScenes: return "detectScenes"
        case .matchColorToClip: return "matchColorToClip"
        case .cleanUpSpeech: return "cleanUpSpeech"
        case .selectMedia: return "selectMedia"
        case .removeMedia: return "removeMedia"
        case .deleteWord: return "deleteWord"
        }
    }
}

nonisolated struct AgentPlan: Equatable, Sendable {
    let commands: [AgentCommand]
    let summary: String
    let reply: String?

    init(commands: [AgentCommand], summary: String, reply: String? = nil) {
        self.commands = commands
        self.summary = summary
        self.reply = reply
    }
}

nonisolated enum AgentCapabilities {
    static let reply = "I can't do that yet. I can: inspect the timeline, media or transcript, remove filler words, clean up pauses and retakes, split at the playhead or at a time, seek the playhead, add clips, audio and titles, edit titles, adjust clip color, select clips, delete, move or trim clips, turn captions on or off, transcribe the selected media, undo and redo."
}

nonisolated struct UnsupportedAgentRequest: LocalizedError {
    var errorDescription: String? {
        AgentCapabilities.reply
    }
}

nonisolated struct InterpretAgentCommandUseCase {
    func execute(prompt: String) throws -> AgentPlan {
        let text = prompt.lowercased()
        var commands: [AgentCommand] = []

        if text.contains("filler") {
            commands.append(.removeFillerWords)
        }
        let mentionsPauses = text.contains("pause") || text.contains("gap") || text.contains("silence")
        let mentionsRetakes = text.contains("retake")
        let isGenericCleanup = text.contains("clean up") || text.contains("cleanup")
        if mentionsPauses || mentionsRetakes || (isGenericCleanup && !text.contains("filler")) {
            let kind: SpeechCleanupKind?
            if mentionsRetakes {
                kind = .retake
            } else if mentionsPauses {
                kind = .pause
            } else {
                kind = nil
            }
            commands.append(.cleanUpSpeech(kind: kind, pacing: pacing(in: text)))
        }
        if text.contains("timeline"),
           text.contains("what") || text.contains("show") || text.contains("describe")
            || text.contains("summary") || text.contains("how long") || text.contains("read") {
            commands.append(.inspectTimeline)
        }
        if text.contains("media"),
           text.contains("list") || text.contains("what") || text.contains("show") || text.contains("read") {
            commands.append(.inspectMedia)
        }
        if text.contains("transcript"),
           text.contains("what") || text.contains("show") || text.contains("read") || text.contains("list") {
            commands.append(.inspectTranscript)
        }
        if text.contains("split") || text.contains("cut here") {
            commands.append(.splitAtPlayhead)
        }
        if text.contains("delete"), text.contains("clip") || text.contains("selection") {
            commands.append(.deleteSelectedClip)
        }
        if text.contains("move"), text.contains("left") {
            commands.append(.moveSelectedClipLeft)
        }
        if text.contains("move"), text.contains("right") {
            commands.append(.moveSelectedClipRight)
        }
        if text.contains("undo") {
            commands.append(.undo)
        }
        if text.contains("redo") {
            commands.append(.redo)
        }
        if text.contains("transcribe") {
            commands.append(.transcribeSelectedAsset)
        }
        if text.contains("caption") {
            let shouldHide = text.contains("off") || text.contains("hide")
            commands.append(shouldHide ? .hideCaptions : .showCaptions)
        }
        if let trimRange = text.range(of: "trim"), let seconds = firstNumber(in: trimClause(after: trimRange, in: text)) {
            let clause = trimClause(after: trimRange, in: text)
            let isLeading = clause.contains("start") || clause.contains("begin") || clause.contains("left")
            commands.append(isLeading ? .trimSelectedLeading(seconds: seconds) : .trimSelectedTrailing(seconds: seconds))
        }

        guard !commands.isEmpty else {
            throw UnsupportedAgentRequest()
        }
        return AgentPlan(commands: commands, summary: AgentCommandSummary.make(for: commands))
    }

    private func pacing(in text: String) -> SpeechPacing {
        if text.contains("tight") || text.contains("fast") || text.contains("snappy") {
            return .tight
        }
        if text.contains("relaxed") || text.contains("slow") {
            return .relaxed
        }
        return .natural
    }

    private func trimClause(after trimRange: Range<String.Index>, in text: String) -> String {
        let remainder = String(text[trimRange.upperBound...])
        let beforeComma = remainder.components(separatedBy: ",").first ?? remainder
        return beforeComma.components(separatedBy: " and ").first ?? beforeComma
    }

    private func firstNumber(in text: String) -> Double? {
        text.split { !$0.isNumber && $0 != "." }.compactMap { Double($0) }.first
    }

}

nonisolated enum AgentCommandSummary {
    static func make(for commands: [AgentCommand]) -> String {
        commands.map { command in
            switch command {
            case .removeFillerWords: return "Removed filler words."
            case .splitAtPlayhead: return "Split at the playhead."
            case .deleteSelectedClip: return "Deleted the selected clip."
            case .moveSelectedClipLeft: return "Moved the clip left."
            case .moveSelectedClipRight: return "Moved the clip right."
            case .trimSelectedLeading(let seconds): return "Trimmed \(seconds)s from the start."
            case .trimSelectedTrailing(let seconds): return "Trimmed \(seconds)s from the end."
            case .undo: return "Undid the last edit."
            case .redo: return "Redid the edit."
            case .showCaptions: return "Turned captions on."
            case .hideCaptions: return "Turned captions off."
            case .transcribeSelectedAsset: return "Transcribed the selected media."
            case .inspectTimeline: return "Read the timeline."
            case .inspectMedia: return "Read the media pool."
            case .inspectTranscript: return "Read the transcript."
            case .seekPlayhead(let seconds): return "Moved the playhead to \(seconds)s."
            case .splitAtTime(let seconds): return "Split at \(seconds)s."
            case .addTitle(let text): return "Added the title \"\(text)\"."
            case .selectClip(let index): return "Selected clip \(index)."
            case .addClip(let name): return "Added the clip \(name)."
            case .addAudio(let name): return "Added the audio \(name)."
            case .setTitleText(let text): return "Changed the title text to \"\(text)\"."
            case .setTitleColor(let color): return "Changed the title color to \(color.rawValue)."
            case .setTitleStyle(let style): return "Changed the title style to \(style.displayName)."
            case .setClipExposure(let value): return "Set exposure to \(value)."
            case .setClipContrast(let value): return "Set contrast to \(value)."
            case .setClipSaturation(let value): return "Set saturation to \(value)."
            case .setClipTemperature(let value): return "Set temperature to \(value)."
            case .resetClipColor: return "Reset the clip color."
            case .markIn: return "Marked the in point."
            case .markOut: return "Marked the out point."
            case .clearRange: return "Cleared the export range."
            case .selectAudioClip(let track, let index): return "Selected audio clip \(index) on track \(track)."
            case .moveSelectedAudioClip(let seconds): return "Moved the audio clip by \(seconds)s."
            case .trimSelectedAudioClip(let edge, let seconds): return "Trimmed \(seconds)s from the \(edge) of the audio clip."
            case .createAudioTrack: return "Added an audio track."
            case .deleteAudioTrack(let index): return "Deleted audio track \(index)."
            case .detectScenes: return "Detected scenes and split the clip."
            case .matchColorToClip(let index): return "Matched the color to clip \(index)."
            case .cleanUpSpeech(let kind, let pacing): return "Cleaned up \(kind?.title.lowercased() ?? "speech") at \(pacing.rawValue) pace."
            case .selectMedia(let index): return "Selected media \(index)."
            case .removeMedia(let name): return "Removed the media \(name)."
            case .deleteWord(let text): return "Cut every \"\(text)\" from the transcript."
            }
        }
        .joined(separator: " ")
    }
}
