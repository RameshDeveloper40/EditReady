import Foundation

nonisolated final class KeychainAgentModelConfigurationStore: AgentModelConfigurationStore {
    private let secretStore: KeychainSecretStore
    private let defaults: UserDefaults
    private let endpointDefaultsKey = "agent.model.endpoint"
    private let modelNameDefaultsKey = "agent.model.name"

    init(
        keychainService: String = "com.editready.agent",
        apiKeyAccount: String = "agent-api-key",
        defaults: UserDefaults = .standard
    ) {
        secretStore = KeychainSecretStore(service: keychainService, account: apiKeyAccount)
        self.defaults = defaults
    }

    func load() throws -> AgentModelConfiguration {
        AgentModelConfiguration(
            endpointURL: defaults.string(forKey: endpointDefaultsKey),
            modelName: defaults.string(forKey: modelNameDefaultsKey),
            apiKey: try secretStore.read()
        )
    }

    func save(_ configuration: AgentModelConfiguration) throws {
        try secretStore.save(configuration.apiKey)
        saveToDefaults(configuration.endpointURL, forKey: endpointDefaultsKey)
        saveToDefaults(configuration.modelName, forKey: modelNameDefaultsKey)
    }

    private func saveToDefaults(_ value: String?, forKey key: String) {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(trimmed, forKey: key)
        }
    }
}
