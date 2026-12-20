import Foundation

nonisolated struct GenerationConfiguration: Equatable, Sendable {
    var serviceName: String?
    var baseURL: String?
    var apiKey: String?
    var modelIDs: [GenerationCapability: String]

    init(
        serviceName: String? = nil,
        baseURL: String? = nil,
        apiKey: String? = nil,
        modelIDs: [GenerationCapability: String] = [:]
    ) {
        self.serviceName = serviceName
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.modelIDs = modelIDs
    }

    static let empty = GenerationConfiguration()

    var trimmedAPIKey: String? {
        let trimmed = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var endpointURL: URL? {
        let trimmed = baseURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host() != nil else { return nil }
        return url
    }

    var displayName: String {
        let trimmed = serviceName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        return endpointURL?.host() ?? "Generation Agent"
    }

    func modelID(for capability: GenerationCapability) -> String? {
        let trimmed = modelIDs[capability]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var supportedCapabilities: Set<GenerationCapability> {
        let configured = Set(modelIDs.keys.filter { modelID(for: $0) != nil })
        return configured.isEmpty ? Set(GenerationCapability.allCases) : configured
    }
}

nonisolated protocol GenerationConfigurationStore {
    func load() throws -> GenerationConfiguration
    func saveAPIKey(_ apiKey: String?) throws
    func saveEndpoint(_ endpointURL: String) throws
    func saveServiceName(_ serviceName: String) throws
    func saveModelID(_ modelID: String, for capability: GenerationCapability) throws
}
