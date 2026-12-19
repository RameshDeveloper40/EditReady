import Foundation

nonisolated final class KeychainGenerationConfigurationStore: GenerationConfigurationStore {
    private let secretStore: KeychainSecretStore
    private let defaults: UserDefaults
    private let modelIDDefaultsPrefix = "generation.model."
    private let endpointDefaultsKey = "generation.endpoint"
    private let serviceNameDefaultsKey = "generation.serviceName"

    init(
        keychainService: String = "com.editready.generation",
        apiKeyAccount: String = "generation-api-key",
        defaults: UserDefaults = .standard
    ) {
        secretStore = KeychainSecretStore(service: keychainService, account: apiKeyAccount)
        self.defaults = defaults
    }

    func load() throws -> GenerationConfiguration {
        GenerationConfiguration(
            serviceName: defaults.string(forKey: serviceNameDefaultsKey),
            baseURL: defaults.string(forKey: endpointDefaultsKey),
            apiKey: try secretStore.read(),
            modelIDs: Dictionary(
                uniqueKeysWithValues: GenerationCapability.allCases.compactMap { capability in
                    defaults.string(forKey: modelIDDefaultsKey(for: capability)).map { (capability, $0) }
                }
            )
        )
    }

    func saveAPIKey(_ apiKey: String?) throws {
        try secretStore.save(apiKey)
    }

    func saveEndpoint(_ endpointURL: String) throws {
        saveToDefaults(endpointURL, forKey: endpointDefaultsKey)
    }

    func saveServiceName(_ serviceName: String) throws {
        saveToDefaults(serviceName, forKey: serviceNameDefaultsKey)
    }

    func saveModelID(_ modelID: String, for capability: GenerationCapability) throws {
        saveToDefaults(modelID, forKey: modelIDDefaultsKey(for: capability))
    }

    private func saveToDefaults(_ value: String, forKey key: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(trimmed, forKey: key)
        }
    }

    private func modelIDDefaultsKey(for capability: GenerationCapability) -> String {
        modelIDDefaultsPrefix + capability.rawValue
    }
}
