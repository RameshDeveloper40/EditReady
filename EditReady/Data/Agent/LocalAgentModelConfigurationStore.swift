import Foundation

nonisolated final class LocalAgentModelConfigurationStore: AgentModelConfigurationStore {
    private let secretStore: any SecretStoring
    private let defaults: UserDefaults
    private let endpointDefaultsKey = "agent.model.endpoint"
    private let modelNameDefaultsKey = "agent.model.name"
    private let temperatureDefaultsKey = "agent.model.temperature"

    init(
        account: String = "agent-api-key",
        defaults: UserDefaults = .standard,
        secretStore: (any SecretStoring)? = nil
    ) {
        self.secretStore = secretStore ?? FileSecretStore(account: account)
        self.defaults = defaults
    }

    func load() throws -> AgentModelConfiguration {
        AgentModelConfiguration(
            endpointURL: defaults.string(forKey: endpointDefaultsKey),
            modelName: defaults.string(forKey: modelNameDefaultsKey),
            apiKey: try secretStore.read(),
            temperature: defaults.object(forKey: temperatureDefaultsKey) as? Double ?? 0
        )
    }

    func save(_ configuration: AgentModelConfiguration) throws {
        try secretStore.save(configuration.apiKey)
        saveToDefaults(configuration.endpointURL, forKey: endpointDefaultsKey)
        saveToDefaults(configuration.modelName, forKey: modelNameDefaultsKey)
        defaults.set(configuration.normalizedTemperature, forKey: temperatureDefaultsKey)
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
