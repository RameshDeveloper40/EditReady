import Foundation

nonisolated final class UserDefaultsAgentConversationStore: AgentConversationStore {
    private let defaults: UserDefaults
    private let storageKey = "agent.conversations"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() throws -> [AgentConversation] {
        guard let data = defaults.data(forKey: storageKey) else { return [] }
        return try JSONDecoder().decode([AgentConversation].self, from: data)
    }

    func save(_ conversations: [AgentConversation]) throws {
        let data = try JSONEncoder().encode(conversations)
        defaults.set(data, forKey: storageKey)
    }
}
