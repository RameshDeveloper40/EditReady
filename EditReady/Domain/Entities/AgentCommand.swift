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
    case applyColorCorrectionPreset(preset: ColorCorrectionPreset)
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
    case addMarker(name: String)
    case deleteMarker(index: Int)
    case setClipSpeed(value: Double)
    case setClipFreezeFrame(frozen: Bool)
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

nonisolated struct AgentCommandDescriptor: Sendable {
    let command: AgentCommand
    /// Name used when executing/reporting a command internally (matches the historical tool name).
    let executionName: String
    /// Name used on the MCP wire (snake_case).
    let mcpName: String
    let category: AgentActionCategory
    let isDestructive: Bool
}

nonisolated struct AgentCommandCatalog {
    static func descriptor(for command: AgentCommand) -> AgentCommandDescriptor {
        switch command {
        case .removeFillerWords:
            return .init(command: command, executionName: "removeFillerWords", mcpName: "remove_filler_words", category: .editing, isDestructive: true)
        case .splitAtPlayhead:
            return .init(command: command, executionName: "splitAtPlayhead", mcpName: "split_at_playhead", category: .editing, isDestructive: false)
        case .deleteSelectedClip:
            return .init(command: command, executionName: "deleteSelectedClip", mcpName: "delete_selected_clip", category: .editing, isDestructive: true)
        case .moveSelectedClipLeft, .moveSelectedClipRight:
            return .init(command: command, executionName: "moveSelectedClip", mcpName: "move_selected_clip", category: .editing, isDestructive: false)
        case .trimSelectedLeading, .trimSelectedTrailing:
            return .init(command: command, executionName: "trimSelectedClip", mcpName: "trim_selected_clip", category: .editing, isDestructive: true)
        case .undo:
            return .init(command: command, executionName: "undo", mcpName: "undo", category: .history, isDestructive: false)
        case .redo:
            return .init(command: command, executionName: "redo", mcpName: "redo", category: .history, isDestructive: false)
        case .showCaptions:
            return .init(command: command, executionName: "showCaptions", mcpName: "show_captions", category: .captions, isDestructive: false)
        case .hideCaptions:
            return .init(command: command, executionName: "hideCaptions", mcpName: "hide_captions", category: .captions, isDestructive: false)
        case .transcribeSelectedAsset:
            return .init(command: command, executionName: "transcribeSelectedAsset", mcpName: "transcribe_selected_asset", category: .transcription, isDestructive: false)
        case .inspectTimeline:
            return .init(command: command, executionName: "inspectTimeline", mcpName: "inspect_timeline", category: .inspection, isDestructive: false)
        case .inspectMedia:
            return .init(command: command, executionName: "inspectMedia", mcpName: "inspect_media", category: .inspection, isDestructive: false)
        case .inspectTranscript:
            return .init(command: command, executionName: "inspectTranscript", mcpName: "inspect_transcript", category: .inspection, isDestructive: false)
        case .seekPlayhead:
            return .init(command: command, executionName: "seekPlayhead", mcpName: "seek_playhead", category: .editing, isDestructive: false)
        case .splitAtTime:
            return .init(command: command, executionName: "splitAtTime", mcpName: "split_at_time", category: .editing, isDestructive: false)
        case .addTitle:
            return .init(command: command, executionName: "addTitle", mcpName: "add_title", category: .editing, isDestructive: false)
        case .selectClip:
            return .init(command: command, executionName: "selectClip", mcpName: "select_clip", category: .editing, isDestructive: false)
        case .addClip:
            return .init(command: command, executionName: "addClip", mcpName: "add_clip", category: .editing, isDestructive: false)
        case .addAudio:
            return .init(command: command, executionName: "addAudio", mcpName: "add_audio", category: .editing, isDestructive: false)
        case .setTitleText:
            return .init(command: command, executionName: "setTitleText", mcpName: "set_title_text", category: .editing, isDestructive: false)
        case .setTitleColor:
            return .init(command: command, executionName: "setTitleColor", mcpName: "set_title_color", category: .editing, isDestructive: false)
        case .setTitleStyle:
            return .init(command: command, executionName: "setTitleStyle", mcpName: "set_title_style", category: .editing, isDestructive: false)
        case .setClipExposure:
            return .init(command: command, executionName: "setClipExposure", mcpName: "set_clip_exposure", category: .editing, isDestructive: false)
        case .setClipContrast:
            return .init(command: command, executionName: "setClipContrast", mcpName: "set_clip_contrast", category: .editing, isDestructive: false)
        case .setClipSaturation:
            return .init(command: command, executionName: "setClipSaturation", mcpName: "set_clip_saturation", category: .editing, isDestructive: false)
        case .setClipTemperature:
            return .init(command: command, executionName: "setClipTemperature", mcpName: "set_clip_temperature", category: .editing, isDestructive: false)
        case .resetClipColor:
            return .init(command: command, executionName: "resetClipColor", mcpName: "reset_clip_color", category: .editing, isDestructive: false)
        case .applyColorCorrectionPreset:
            return .init(command: command, executionName: "applyColorCorrectionPreset", mcpName: "apply_color_correction_preset", category: .editing, isDestructive: false)
        case .markIn:
            return .init(command: command, executionName: "markIn", mcpName: "mark_in", category: .editing, isDestructive: false)
        case .markOut:
            return .init(command: command, executionName: "markOut", mcpName: "mark_out", category: .editing, isDestructive: false)
        case .clearRange:
            return .init(command: command, executionName: "clearRange", mcpName: "clear_range", category: .editing, isDestructive: false)
        case .selectAudioClip:
            return .init(command: command, executionName: "selectAudioClip", mcpName: "select_audio_clip", category: .editing, isDestructive: false)
        case .moveSelectedAudioClip:
            return .init(command: command, executionName: "moveSelectedAudioClip", mcpName: "move_selected_audio_clip", category: .editing, isDestructive: false)
        case .trimSelectedAudioClip:
            return .init(command: command, executionName: "trimSelectedAudioClip", mcpName: "trim_selected_audio_clip", category: .editing, isDestructive: false)
        case .createAudioTrack:
            return .init(command: command, executionName: "createAudioTrack", mcpName: "create_audio_track", category: .editing, isDestructive: false)
        case .deleteAudioTrack:
            return .init(command: command, executionName: "deleteAudioTrack", mcpName: "delete_audio_track", category: .editing, isDestructive: false)
        case .detectScenes:
            return .init(command: command, executionName: "detectScenes", mcpName: "detect_scenes", category: .editing, isDestructive: false)
        case .matchColorToClip:
            return .init(command: command, executionName: "matchColorToClip", mcpName: "match_color_to_clip", category: .editing, isDestructive: false)
        case .cleanUpSpeech:
            return .init(command: command, executionName: "cleanUpSpeech", mcpName: "clean_up_speech", category: .editing, isDestructive: false)
        case .selectMedia:
            return .init(command: command, executionName: "selectMedia", mcpName: "select_media", category: .editing, isDestructive: false)
        case .removeMedia:
            return .init(command: command, executionName: "removeMedia", mcpName: "remove_media", category: .editing, isDestructive: false)
        case .deleteWord:
            return .init(command: command, executionName: "deleteWord", mcpName: "delete_word", category: .editing, isDestructive: false)
        case .addMarker:
            return .init(command: command, executionName: "addMarker", mcpName: "add_marker", category: .editing, isDestructive: false)
        case .deleteMarker:
            return .init(command: command, executionName: "deleteMarker", mcpName: "delete_marker", category: .editing, isDestructive: false)
        case .setClipSpeed:
            return .init(command: command, executionName: "setClipSpeed", mcpName: "set_clip_speed", category: .editing, isDestructive: false)
        case .setClipFreezeFrame:
            return .init(command: command, executionName: "setClipFreezeFrame", mcpName: "set_clip_freeze_frame", category: .editing, isDestructive: false)
        }
    }

    static var destructiveCommandNames: Set<String> {
        ["remove_filler_words", "delete_selected_clip", "trim_selected_clip"]
    }

    static func summary(for commands: [AgentCommand]) -> String {
        commands.map { summary(for: $0) }.joined(separator: " ")
    }

    private static func summary(for command: AgentCommand) -> String {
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
        case .applyColorCorrectionPreset(let preset): return "Applied the \(preset.displayName.lowercased()) color preset."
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
        case .addMarker(let name): return "Added the marker \"\(name)\"."
        case .deleteMarker(let index): return "Deleted marker \(index)."
        case .setClipSpeed(let value): return "Set clip speed to \(value)x."
        case .setClipFreezeFrame(let frozen): return frozen ? "Froze the selected clip." : "Cleared the freeze frame."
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

    func affectedClipIDs(selectedClipID: UUID?, clips: [TimelineClip]) -> Set<UUID> {
        var ids = Set<UUID>()
        for command in commands {
            switch command {
            case .selectClip(let index):
                if index >= 1, index <= clips.count {
                    ids.insert(clips[index - 1].id)
                }
            case .setClipSpeed, .setClipExposure, .setClipContrast,
                 .setClipSaturation, .setClipTemperature, .resetClipColor,
                 .applyColorCorrectionPreset, .trimSelectedLeading,
                 .trimSelectedTrailing, .moveSelectedClipLeft,
                 .moveSelectedClipRight, .deleteSelectedClip,
                 .splitAtPlayhead:
                if let selectedClipID {
                    ids.insert(selectedClipID)
                }
            default:
                break
            }
        }
        return ids
    }
}

nonisolated enum AgentCapabilities {
    static let reply = "I can't do that yet. I can: inspect the timeline, media or transcript, remove filler words, clean up pauses and retakes, split at the playhead or at a time, seek the playhead, add clips, audio and titles, edit titles, adjust clip color, apply color correction presets (cinematic, vivid, warm, cool, bright, muted), select clips, delete, move or trim clips, turn captions on or off, transcribe the selected media, undo and redo."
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
        if text.contains("marker") {
            if text.contains("delete") || text.contains("remove") {
                if let markerNumber = firstNumber(in: text) {
                    commands.append(.deleteMarker(index: Int(markerNumber)))
                }
            } else if text.contains("add") || text.contains("place") || text.contains("new") || text.contains("put") {
                commands.append(.addMarker(name: "Marker"))
            }
        }
        if ColorCorrectionPreset.requestsColorCorrection(in: text) {
            let preset = ColorCorrectionPreset.matched(in: text) ?? .balanced
            commands.append(.applyColorCorrectionPreset(preset: preset))
        }
        if text.contains("speed"), let speedValue = firstNumber(in: text) {
            commands.append(.setClipSpeed(value: speedValue))
        }
        if text.contains("freeze") {
            commands.append(.setClipFreezeFrame(frozen: !text.contains("unfreeze")))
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
        AgentCommandCatalog.summary(for: commands)
    }
}
