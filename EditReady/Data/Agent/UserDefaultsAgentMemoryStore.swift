import Foundation

nonisolated enum AgentMemoryStoreError: LocalizedError {
    case unreadable(reason: String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Saved agent memory could not be read: \(reason)"
        }
    }
}

nonisolated final class UserDefaultsAgentMemoryStore: AgentMemoryStore {
    private static let storageKey = "agent.memory"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() throws -> AgentMemory {
        guard let data = defaults.data(forKey: Self.storageKey) else { return AgentMemory() }
        do {
            return try JSONDecoder().decode(AgentMemory.self, from: data)
        } catch {
            throw AgentMemoryStoreError.unreadable(reason: error.localizedDescription)
        }
    }

    func save(_ memory: AgentMemory) throws {
        defaults.set(try JSONEncoder().encode(memory), forKey: Self.storageKey)
    }
}
