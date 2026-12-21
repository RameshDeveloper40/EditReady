import Foundation

nonisolated enum AgentReference: Identifiable, Equatable, Sendable {
    case project(name: String)
    case clip(id: UUID, name: String, range: TimeRange)
    case audioClip(id: UUID, name: String, range: TimeRange)
    case title(id: UUID, name: String, range: TimeRange)
    case transcriptWord(wordID: UUID, text: String, range: TimeRange)
    case playhead(seconds: Double)
    case link(url: URL, title: String)

    var id: String {
        switch self {
        case .project(let name): return "project-\(name)"
        case .clip(let id, _, _): return "clip-\(id.uuidString)"
        case .audioClip(let id, _, _): return "audio-\(id.uuidString)"
        case .title(let id, _, _): return "title-\(id.uuidString)"
        case .transcriptWord(let wordID, _, _): return "word-\(wordID.uuidString)"
        case .playhead: return "playhead"
        case .link(let url, _): return "link-\(url.absoluteString)"
        }
    }

    var label: String {
        switch self {
        case .project(let name):
            return "project \"\(name)\""
        case .clip(_, let name, let range):
            return "clip \"\(name)\" at \(rangeLabel(range))"
        case .audioClip(_, let name, let range):
            return "audio \"\(name)\" at \(rangeLabel(range))"
        case .title(_, let name, let range):
            return "title \"\(name)\" at \(rangeLabel(range))"
        case .transcriptWord(_, let text, let range):
            return "transcript word \"\(text)\" at \(rangeLabel(range))"
        case .playhead(let seconds):
            return "playhead at \(seconds.clockLabel)"
        case .link(let url, let title):
            return "link \"\(title)\" (\(url.host() ?? url.absoluteString))"
        }
    }

    private func rangeLabel(_ range: TimeRange) -> String {
        "\(range.start.clockLabel)-\(range.end.clockLabel)"
    }
}

extension AgentPlan {
    func naming(_ references: [AgentReference]) -> AgentPlan {
        guard !references.isEmpty else { return self }
        let referenceSummary = references.map(\.label).joined(separator: ", ")
        return AgentPlan(commands: commands, summary: "Using \(referenceSummary). \(summary)", reply: reply)
    }
}
