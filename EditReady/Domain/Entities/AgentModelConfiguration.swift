import Foundation

nonisolated struct AgentModelConfiguration: Equatable, Sendable {
    var endpointURL: String?
    var modelName: String?
    var apiKey: String?
    var temperature: Double

    init(
        endpointURL: String? = nil,
        modelName: String? = nil,
        apiKey: String? = nil,
        temperature: Double = 0
    ) {
        self.endpointURL = endpointURL
        self.modelName = modelName
        self.apiKey = apiKey
        self.temperature = temperature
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

    var normalizedTemperature: Double {
        min(max(temperature, 0), 2)
    }

    var isLoopbackEndpoint: Bool {
        guard let host = endpoint?.host()?.lowercased() else { return false }
        return host == "localhost"
            || host == "127.0.0.1"
            || host == "::1"
            || host.hasSuffix(".localhost")
    }

    var requiresAPIKey: Bool {
        !isLoopbackEndpoint
    }

    var isConfigured: Bool {
        endpoint != nil
            && trimmedModelName != nil
            && (trimmedAPIKey != nil || !requiresAPIKey)
    }
}

nonisolated protocol AgentModelConfigurationStore {
    func load() throws -> AgentModelConfiguration
    func save(_ configuration: AgentModelConfiguration) throws
}
