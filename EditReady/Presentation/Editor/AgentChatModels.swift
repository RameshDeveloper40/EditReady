import Foundation

struct AgentCommandReport {
    var performedCommands: [AgentCommand] = []
    var skippedReasons: [String] = []
    var answers: [String] = []

    var didPerformAnything: Bool { !performedCommands.isEmpty }
}

struct AgentSettings: Equatable {
    var autoApplyEdits = true
    var detailedReplies = false
    var autoAllowCategories: Set<AgentActionCategory> = Set(AgentActionCategory.allCases)
}

enum AgentModelConnectionResult: Equatable {
    case success(String)
    case failure(String)
}

struct QueuedAgentPrompt: Identifiable, Equatable, Sendable {
    let id: UUID
    let text: String

    init(id: UUID = UUID(), text: String) {
        self.id = id
        self.text = text
    }
}

nonisolated struct AgentMessage: Identifiable, Equatable, Codable, Sendable {
    nonisolated enum Role: String, Codable, Sendable {
        case user
        case assistant
        case error
    }

    let id: UUID
    let role: Role
    let text: String

    init(id: UUID = UUID(), role: Role, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}
