import Foundation

nonisolated struct AgentMemoryEntry: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let prompt: String
    let summary: String?
    let recordedAt: Date

    init(id: UUID = UUID(), prompt: String, summary: String?, recordedAt: Date = Date()) {
        self.id = id
        self.prompt = prompt
        self.summary = summary
        self.recordedAt = recordedAt
    }
}

nonisolated struct AgentMemory: Equatable, Codable, Sendable {
    static let maximumEntryCount = 50
    static let contextEntryCount = 5

    private(set) var entries: [AgentMemoryEntry]

    init(entries: [AgentMemoryEntry] = []) {
        self.entries = Array(entries.prefix(Self.maximumEntryCount))
    }

    var recentPrompts: [String] {
        entries.prefix(Self.contextEntryCount).map(\.prompt)
    }

    mutating func record(prompt: String, summary: String?, at date: Date = Date()) {
        entries.insert(
            AgentMemoryEntry(prompt: prompt, summary: summary, recordedAt: date),
            at: 0
        )
        if entries.count > Self.maximumEntryCount {
            entries.removeLast(entries.count - Self.maximumEntryCount)
        }
    }

    mutating func clear() {
        entries.removeAll()
    }
}

nonisolated protocol AgentMemoryStore {
    func load() throws -> AgentMemory
    func save(_ memory: AgentMemory) throws
}
