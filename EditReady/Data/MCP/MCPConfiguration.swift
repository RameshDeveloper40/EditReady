import Foundation

nonisolated struct MCPConfiguration: Equatable, Sendable {
    var isEnabled: Bool
    var port: UInt16

    static let `default` = MCPConfiguration(isEnabled: true, port: 8765)
}

nonisolated protocol MCPConfigurationStore {
    func loadConfiguration() throws -> MCPConfiguration
    func saveConfiguration(_ configuration: MCPConfiguration) throws
    func loadToken() throws -> String?
    func saveToken(_ token: String) throws
}

nonisolated final class KeychainMCPConfigurationStore: MCPConfigurationStore {
    private let defaults: UserDefaults
    private let secretStore: KeychainSecretStore
    private let enabledKey = "mcp.server.enabled"
    private let portKey = "mcp.server.port"

    init(
        defaults: UserDefaults = .standard,
        keychainService: String = "com.editready.mcp",
        tokenAccount: String = "mcp-token"
    ) {
        self.defaults = defaults
        secretStore = KeychainSecretStore(service: keychainService, account: tokenAccount)
    }

    func loadConfiguration() throws -> MCPConfiguration {
        let storedPort = defaults.integer(forKey: portKey)
        let port = storedPort > 0 && storedPort <= Int(UInt16.max)
            ? UInt16(storedPort)
            : MCPConfiguration.default.port
        let isEnabled = defaults.object(forKey: enabledKey) as? Bool ?? MCPConfiguration.default.isEnabled
        return MCPConfiguration(isEnabled: isEnabled, port: port)
    }

    func saveConfiguration(_ configuration: MCPConfiguration) throws {
        defaults.set(configuration.isEnabled, forKey: enabledKey)
        defaults.set(Int(configuration.port), forKey: portKey)
    }

    func loadToken() throws -> String? {
        try secretStore.read()
    }

    func saveToken(_ token: String) throws {
        try secretStore.save(token)
    }
}

nonisolated final class InMemoryMCPConfigurationStore: MCPConfigurationStore {
    private var configuration = MCPConfiguration.default
    private var token: String?

    func loadConfiguration() throws -> MCPConfiguration {
        configuration
    }

    func saveConfiguration(_ configuration: MCPConfiguration) throws {
        self.configuration = configuration
    }

    func loadToken() throws -> String? {
        token
    }

    func saveToken(_ token: String) throws {
        self.token = token
    }
}
