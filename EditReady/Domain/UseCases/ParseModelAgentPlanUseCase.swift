import Foundation

nonisolated enum InvalidAgentPlanError: LocalizedError, Equatable {
    case invalidFormat
    case emptyPlan
    case missingCommandType
    case unknownCommand(String)
    case missingTrimSeconds
    case unsafeTrimSeconds(Double)
    case missingTimeSeconds
    case unsafeTimeSeconds(Double)
    case missingTitleText
    case invalidClipIndex(Int)
    case missingMediaName
    case unknownTitleColor(String)
    case unknownTitleStyle(String)
    case missingColorValue
    case outOfRangeColorValue(Double)
    case unknownEdge(String)
    case invalidNumber(String)
    case unknownCleanupKind(String)
    case unknownPace(String)
    case unknownColorPreset(String)
    case missingFreezeFlag

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "The model reply was not a valid edit plan. Nothing was applied."
        case .emptyPlan:
            return "The model returned no edits. Nothing was applied."
        case .missingCommandType:
            return "The model returned an edit without a type. Nothing was applied."
        case .unknownCommand(let type):
            return "The model suggested an unknown edit (\(type)). Nothing was applied."
        case .missingTrimSeconds:
            return "The model suggested a trim without a duration. Nothing was applied."
        case .unsafeTrimSeconds(let seconds):
            return "The model suggested trimming \(seconds)s, outside the safe range of 30s. Nothing was applied."
        case .missingTimeSeconds:
            return "The model suggested moving the playhead without a time. Nothing was applied."
        case .unsafeTimeSeconds(let seconds):
            return "The model suggested the time \(seconds)s, outside the timeline. Nothing was applied."
        case .missingTitleText:
            return "The model suggested a title without text. Nothing was applied."
        case .invalidClipIndex(let index):
            return "The model suggested clip \(index), which is not a valid position. Nothing was applied."
        case .missingMediaName:
            return "The model suggested adding media without a name. Nothing was applied."
        case .unknownTitleColor(let color):
            return "The model suggested the unknown title color \(color). Nothing was applied."
        case .unknownTitleStyle(let style):
            return "The model suggested the unknown title style \(style). Nothing was applied."
        case .missingColorValue:
            return "The model suggested a color change without a value. Nothing was applied."
        case .outOfRangeColorValue(let value):
            return "The model suggested the color value \(value), outside the supported range. Nothing was applied."
        case .unknownEdge(let edge):
            return "The model suggested the unknown clip edge \(edge). Nothing was applied."
        case .invalidNumber(let key):
            return "The model suggested an invalid \(key) value. Nothing was applied."
        case .unknownCleanupKind(let kind):
            return "The model suggested the unknown cleanup kind \(kind). Nothing was applied."
        case .unknownPace(let pace):
            return "The model suggested the unknown pace \(pace). Nothing was applied."
        case .unknownColorPreset(let preset):
            return "The model suggested the unknown color preset \(preset). Nothing was applied."
        case .missingFreezeFlag:
            return "The model suggested a freeze change without the frozen flag. Nothing was applied."
        }
    }
}

nonisolated struct ParseModelAgentPlanUseCase {
    static let maximumTrimSeconds = 30.0

    func execute(_ content: String) throws -> AgentPlan {
        guard let jsonText = Self.extractJSONObject(from: content),
              let data = jsonText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InvalidAgentPlanError.invalidFormat
        }
        let rawCommands = object["commands"] as? [[String: Any]] ?? []
        let trimmedReply = (object["reply"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let reply = (trimmedReply?.isEmpty ?? true) ? nil : trimmedReply
        guard !rawCommands.isEmpty || reply != nil else {
            throw InvalidAgentPlanError.emptyPlan
        }
        let commands = try rawCommands.map(command(from:))
        return AgentPlan(
            commands: commands,
            summary: AgentCommandSummary.make(for: commands),
            reply: reply
        )
    }

    private func command(from raw: [String: Any]) throws -> AgentCommand {
        guard let type = raw["type"] as? String else {
            throw InvalidAgentPlanError.missingCommandType
        }
        switch type {
        case "removeFillerWords": return .removeFillerWords
        case "splitAtPlayhead": return .splitAtPlayhead
        case "deleteSelectedClip": return .deleteSelectedClip
        case "moveSelectedClipLeft": return .moveSelectedClipLeft
        case "moveSelectedClipRight": return .moveSelectedClipRight
        case "trimSelectedLeading": return .trimSelectedLeading(seconds: try trimSeconds(from: raw))
        case "trimSelectedTrailing": return .trimSelectedTrailing(seconds: try trimSeconds(from: raw))
        case "undo": return .undo
        case "redo": return .redo
        case "showCaptions": return .showCaptions
        case "hideCaptions": return .hideCaptions
        case "transcribeSelectedAsset": return .transcribeSelectedAsset
        case "inspectTimeline": return .inspectTimeline
        case "inspectMedia": return .inspectMedia
        case "inspectTranscript": return .inspectTranscript
        case "seekPlayhead": return .seekPlayhead(seconds: try timeSeconds(from: raw))
        case "splitAtTime": return .splitAtTime(seconds: try timeSeconds(from: raw))
        case "addTitle": return .addTitle(text: try titleText(from: raw))
        case "selectClip": return .selectClip(index: try clipIndex(from: raw))
        case "addClip": return .addClip(named: try mediaName(from: raw))
        case "addAudio": return .addAudio(named: try mediaName(from: raw))
        case "setTitleText": return .setTitleText(text: try titleText(from: raw))
        case "setTitleColor": return .setTitleColor(color: try titleColor(from: raw))
        case "setTitleStyle": return .setTitleStyle(style: try titleStyle(from: raw))
        case "setClipExposure":
            return .setClipExposure(value: try colorValue(from: raw, in: ColorCorrection.exposureRange))
        case "setClipContrast":
            return .setClipContrast(value: try colorValue(from: raw, in: ColorCorrection.contrastRange))
        case "setClipSaturation":
            return .setClipSaturation(value: try colorValue(from: raw, in: ColorCorrection.saturationRange))
        case "setClipTemperature":
            return .setClipTemperature(value: try colorValue(from: raw, in: ColorCorrection.temperatureRange))
        case "resetClipColor": return .resetClipColor
        case "applyColorCorrectionPreset":
            return .applyColorCorrectionPreset(preset: try colorPreset(from: raw))
        case "markIn": return .markIn
        case "markOut": return .markOut
        case "clearRange": return .clearRange
        case "selectAudioClip":
            return .selectAudioClip(track: try positiveInt(from: raw, key: "track"), index: try positiveInt(from: raw, key: "index"))
        case "moveSelectedAudioClip":
            return .moveSelectedAudioClip(seconds: try offsetSeconds(from: raw))
        case "trimSelectedAudioClip":
            return .trimSelectedAudioClip(edge: try clipEdge(from: raw), seconds: try trimSeconds(from: raw))
        case "createAudioTrack": return .createAudioTrack
        case "deleteAudioTrack":
            return .deleteAudioTrack(index: try positiveInt(from: raw, key: "index"))
        case "detectScenes": return .detectScenes
        case "matchColorToClip":
            return .matchColorToClip(index: try positiveInt(from: raw, key: "index"))
        case "cleanUpSpeech":
            return .cleanUpSpeech(kind: try cleanupKind(from: raw), pacing: try speechPacing(from: raw))
        case "selectMedia":
            return .selectMedia(index: try positiveInt(from: raw, key: "index"))
        case "removeMedia":
            return .removeMedia(named: try mediaName(from: raw))
        case "deleteWord":
            return .deleteWord(text: try titleText(from: raw))
        case "addMarker":
            return .addMarker(name: markerName(from: raw))
        case "deleteMarker":
            return .deleteMarker(index: try positiveInt(from: raw, key: "index"))
        case "setClipSpeed":
            return .setClipSpeed(value: try speedValue(from: raw))
        case "setClipFreezeFrame":
            return .setClipFreezeFrame(frozen: try freezeFlag(from: raw))
        default:
            throw InvalidAgentPlanError.unknownCommand(type)
        }
    }

    private func trimSeconds(from raw: [String: Any]) throws -> Double {
        guard let seconds = secondsValue(from: raw) else {
            throw InvalidAgentPlanError.missingTrimSeconds
        }
        guard seconds > 0, seconds <= Self.maximumTrimSeconds else {
            throw InvalidAgentPlanError.unsafeTrimSeconds(seconds)
        }
        return seconds
    }

    private func timeSeconds(from raw: [String: Any]) throws -> Double {
        guard let seconds = secondsValue(from: raw) else {
            throw InvalidAgentPlanError.missingTimeSeconds
        }
        guard seconds >= 0 else {
            throw InvalidAgentPlanError.unsafeTimeSeconds(seconds)
        }
        return seconds
    }

    private func secondsValue(from raw: [String: Any]) -> Double? {
        if let value = raw["seconds"] as? Double {
            return value
        }
        if let value = raw["seconds"] as? Int {
            return Double(value)
        }
        return nil
    }

    private func titleText(from raw: [String: Any]) throws -> String {
        let text = (raw["text"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else {
            throw InvalidAgentPlanError.missingTitleText
        }
        return text
    }

    private func clipIndex(from raw: [String: Any]) throws -> Int {
        let index: Int?
        if let value = raw["index"] as? Int {
            index = value
        } else if let value = raw["index"] as? Double {
            index = Int(value)
        } else {
            index = nil
        }
        guard let index, index >= 1 else {
            throw InvalidAgentPlanError.invalidClipIndex(index ?? 0)
        }
        return index
    }

    private func mediaName(from raw: [String: Any]) throws -> String {
        let name = (raw["name"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty else {
            throw InvalidAgentPlanError.missingMediaName
        }
        return name
    }

    private func speedValue(from raw: [String: Any]) throws -> Double {
        try colorValue(from: raw, in: 0.01...16)
    }

    private func freezeFlag(from raw: [String: Any]) throws -> Bool {
        if let frozen = raw["frozen"] as? Bool { return frozen }
        if let enabled = raw["enabled"] as? Bool { return enabled }
        throw InvalidAgentPlanError.missingFreezeFlag
    }

    private func markerName(from raw: [String: Any]) -> String {
        let rawName = (raw["name"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return rawName.isEmpty ? "Marker" : rawName
    }

    private func colorPreset(from raw: [String: Any]) throws -> ColorCorrectionPreset {
        let rawPreset = (raw["preset"] as? String) ?? ""
        guard let preset = ColorCorrectionPreset(rawValue: rawPreset.lowercased()) else {
            throw InvalidAgentPlanError.unknownColorPreset(rawPreset)
        }
        return preset
    }

    private func titleColor(from raw: [String: Any]) throws -> TitleColor {
        let rawColor = (raw["color"] as? String) ?? ""
        guard let color = TitleColor(rawValue: rawColor.lowercased()) else {
            throw InvalidAgentPlanError.unknownTitleColor(rawColor)
        }
        return color
    }

    private func titleStyle(from raw: [String: Any]) throws -> MotionGraphicsStyle {
        let rawStyle = (raw["style"] as? String) ?? ""
        guard let style = MotionGraphicsStyle.allCases.first(where: {
            $0.rawValue.lowercased() == rawStyle.lowercased()
        }) else {
            throw InvalidAgentPlanError.unknownTitleStyle(rawStyle)
        }
        return style
    }

    private func colorValue(from raw: [String: Any], in range: ClosedRange<Double>) throws -> Double {
        guard let value = raw["value"] as? Double ?? (raw["value"] as? Int).map(Double.init) else {
            throw InvalidAgentPlanError.missingColorValue
        }
        guard range.contains(value) else {
            throw InvalidAgentPlanError.outOfRangeColorValue(value)
        }
        return value
    }

    private func positiveInt(from raw: [String: Any], key: String) throws -> Int {
        let value: Int?
        if let intValue = raw[key] as? Int {
            value = intValue
        } else if let doubleValue = raw[key] as? Double {
            value = Int(doubleValue)
        } else {
            value = nil
        }
        guard let value, value >= 1 else {
            throw InvalidAgentPlanError.invalidNumber(key)
        }
        return value
    }

    private func offsetSeconds(from raw: [String: Any]) throws -> Double {
        guard let seconds = secondsValue(from: raw) else {
            throw InvalidAgentPlanError.missingTimeSeconds
        }
        return seconds
    }

    private func clipEdge(from raw: [String: Any]) throws -> TimelineClipEdge {
        let rawEdge = (raw["edge"] as? String)?.lowercased() ?? ""
        switch rawEdge {
        case "leading": return .leading
        case "trailing": return .trailing
        default: throw InvalidAgentPlanError.unknownEdge(rawEdge)
        }
    }

    private func cleanupKind(from raw: [String: Any]) throws -> SpeechCleanupKind? {
        guard let rawKind = raw["kind"] as? String else { return nil }
        let lowered = rawKind.lowercased()
        if lowered == "all" { return nil }
        guard let kind = SpeechCleanupKind(rawValue: lowered) else {
            throw InvalidAgentPlanError.unknownCleanupKind(rawKind)
        }
        return kind
    }

    private func speechPacing(from raw: [String: Any]) throws -> SpeechPacing {
        guard let rawPace = raw["pace"] as? String else { return .natural }
        guard let pacing = SpeechPacing(rawValue: rawPace.lowercased()) else {
            throw InvalidAgentPlanError.unknownPace(rawPace)
        }
        return pacing
    }

    private static func extractJSONObject(from content: String) -> String? {
        guard let start = content.firstIndex(of: "{"),
              let end = content.lastIndex(of: "}"),
              start < end else { return nil }
        return String(content[start...end])
    }
}
