import Foundation

nonisolated struct AgentMention: Identifiable, Equatable, Sendable {
    enum Kind: String, Sendable {
        case project
        case asset
        case clip
    }

    let id: String
    let label: String
    let kind: Kind
    let reference: AgentReference
}

nonisolated enum AgentMentionError: LocalizedError, Equatable {
    case unknownMention(String)

    var errorDescription: String? {
        switch self {
        case .unknownMention(let token):
            return "Unknown reference \(token). Pick a project, asset or clip from the @ list."
        }
    }
}
