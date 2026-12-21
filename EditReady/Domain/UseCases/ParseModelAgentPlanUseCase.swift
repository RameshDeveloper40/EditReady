import Foundation

nonisolated enum InvalidAgentPlanError: LocalizedError, Equatable {
    case invalidFormat
    case emptyPlan
    case missingCommandType
    case unknownCommand(String)
    case missingTrimSeconds
    case unsafeTrimSeconds(Double)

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
        guard let rawCommands = object["commands"] as? [[String: Any]], !rawCommands.isEmpty else {
            throw InvalidAgentPlanError.emptyPlan
        }
        let commands = try rawCommands.map(command(from:))
        return AgentPlan(commands: commands, summary: AgentCommandSummary.make(for: commands))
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
        default:
            throw InvalidAgentPlanError.unknownCommand(type)
        }
    }

    private func trimSeconds(from raw: [String: Any]) throws -> Double {
        let seconds: Double?
        if let value = raw["seconds"] as? Double {
            seconds = value
        } else if let value = raw["seconds"] as? Int {
            seconds = Double(value)
        } else {
            seconds = nil
        }
        guard let seconds else {
            throw InvalidAgentPlanError.missingTrimSeconds
        }
        guard seconds > 0, seconds <= Self.maximumTrimSeconds else {
            throw InvalidAgentPlanError.unsafeTrimSeconds(seconds)
        }
        return seconds
    }

    private static func extractJSONObject(from content: String) -> String? {
        guard let start = content.firstIndex(of: "{"),
              let end = content.lastIndex(of: "}"),
              start < end else { return nil }
        return String(content[start...end])
    }
}
