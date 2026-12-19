import Foundation

nonisolated struct AgentModelConfiguration: Equatable, Sendable {
    var endpointURL: String?
    var modelName: String?
    var apiKey: String?

    init(endpointURL: String? = nil, modelName: String? = nil, apiKey: String? = nil) {
        self.endpointURL = endpointURL
        self.modelName = modelName
        self.apiKey = apiKey
    }

    static let empty = AgentModelConfiguration()

    var trimmedAPIKey: String? {
        let trimmed = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var trimmedModelName: String? {
        let trimmed = modelName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var endpoint: URL? {
        let trimmed = endpointURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host() != nil else { return nil }
        return url
    }

    var isConfigured: Bool {
        endpoint != nil && trimmedAPIKey != nil && trimmedModelName != nil
    }
}

nonisolated protocol AgentModelConfigurationStore {
    func load() throws -> AgentModelConfiguration
    func save(_ configuration: AgentModelConfiguration) throws
}
