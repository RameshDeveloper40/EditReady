import Foundation
import Testing
@testable import EditReady

private final class MCPConfigurationSecretStoreStub: SecretStoring {
    var secret: String?

    func read() throws -> String? { secret }

    func save(_ secret: String?) throws { self.secret = secret }

    func delete() throws { secret = nil }
}

@Suite("MCP configuration stores")
struct MCPConfigurationStoreTests {
    private func makeDefaults() -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "MCPConfigurationStoreTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suiteName)!, suiteName)
    }

    @Test func invalidStoredPortsFallBackToTheDefault() throws {
        let (defaults, suiteName) = makeDefaults()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = LocalMCPConfigurationStore(
            defaults: defaults,
            secretStore: MCPConfigurationSecretStoreStub()
        )

        defaults.set(0, forKey: "mcp.server.port")
        #expect(try store.loadConfiguration().port == MCPConfiguration.default.port)

        defaults.set(Int(UInt16.max) + 1, forKey: "mcp.server.port")
        #expect(try store.loadConfiguration().port == MCPConfiguration.default.port)

        defaults.set(9000, forKey: "mcp.server.port")
        #expect(try store.loadConfiguration().port == 9000)
    }

    @Test func tokenRoundTripsThroughTheSecretStore() throws {
        let (defaults, suiteName) = makeDefaults()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let secretStore = MCPConfigurationSecretStoreStub()
        let store = LocalMCPConfigurationStore(defaults: defaults, secretStore: secretStore)

        #expect(try store.loadToken() == nil)

        try store.saveToken("server-token")

        #expect(try store.loadToken() == "server-token")
        #expect(secretStore.secret == "server-token")
    }

    @Test func inMemoryStoreRoundTripsConfigurationAndToken() throws {
        let store = InMemoryMCPConfigurationStore()
        #expect(try store.loadConfiguration() == .default)
        #expect(try store.loadToken() == nil)

        let configuration = MCPConfiguration(isEnabled: false, port: 9100)
        try store.saveConfiguration(configuration)
        try store.saveToken("token")

        #expect(try store.loadConfiguration() == configuration)
        #expect(try store.loadToken() == "token")
    }
}
