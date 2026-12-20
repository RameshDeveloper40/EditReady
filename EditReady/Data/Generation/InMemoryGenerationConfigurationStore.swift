import Foundation

nonisolated final class InMemoryGenerationConfigurationStore: GenerationConfigurationStore {
    private var configuration = GenerationConfiguration.empty

    func load() throws -> GenerationConfiguration {
        configuration
    }

    func saveAPIKey(_ apiKey: String?) throws {
        configuration.apiKey = apiKey
    }

    func saveEndpoint(_ endpointURL: String) throws {
        configuration.baseURL = endpointURL
    }

    func saveServiceName(_ serviceName: String) throws {
        configuration.serviceName = serviceName
    }

    func saveModelID(_ modelID: String, for capability: GenerationCapability) throws {
        configuration.modelIDs[capability] = modelID
    }
}
