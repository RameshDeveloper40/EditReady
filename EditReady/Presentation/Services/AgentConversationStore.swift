import Foundation

nonisolated struct AgentConversation: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    var title: String
    var messages: [AgentMessage]
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "New Chat",
        messages: [AgentMessage] = [],
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.messages = messages
        self.updatedAt = updatedAt
    }
}

nonisolated protocol AgentConversationStore {
    func load() throws -> [AgentConversation]
    func save(_ conversations: [AgentConversation]) throws
}
