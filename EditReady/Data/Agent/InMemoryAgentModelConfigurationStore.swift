import Foundation

nonisolated final class InMemoryAgentModelConfigurationStore: AgentModelConfigurationStore {
    private var configuration = AgentModelConfiguration.empty

    func load() throws -> AgentModelConfiguration {
        configuration
    }

    func save(_ configuration: AgentModelConfiguration) throws {
        self.configuration = configuration
    }
}
