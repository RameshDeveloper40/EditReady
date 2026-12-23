import Foundation
import SwiftUI
import Testing
@testable import EditReady

private struct MCPTokenStoreFailure: LocalizedError {
    var errorDescription: String? { "Token store unavailable" }
}

private final class FailingTokenMCPStore: MCPConfigurationStore {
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
        throw MCPTokenStoreFailure()
    }
}

@Suite("MCP settings view")
@MainActor
struct MCPSettingsViewTests {
    private func makeService() -> MCPService {
        MCPService(editor: StubMCPEditorActions(), store: InMemoryMCPConfigurationStore())
    }

    @Test func rendersStoppedServer() {
        let service = makeService()

        #expect(service.status == .stopped)
        ViewHost.render(MCPSettingsView(service: service))
    }

    @Test func rendersDisabledServer() {
        let service = makeService()
        service.setEnabled(false)
        #expect(!service.configuration.isEnabled)

        ViewHost.render(MCPSettingsView(service: service))
    }

    @Test func rendersRegeneratedToken() {
        let service = makeService()
        service.setEnabled(false)
        let originalToken = service.token
        service.regenerateToken()
        #expect(service.token != originalToken)

        ViewHost.render(MCPSettingsView(service: service))
    }

    @Test func rendersCustomPort() {
        let service = makeService()
        service.setEnabled(false)
        service.setPort(9100)
        #expect(service.configuration.port == 9100)

        ViewHost.render(MCPSettingsView(service: service))
    }

    @Test func rendersRunningServer() throws {
        let store = InMemoryMCPConfigurationStore()
        try store.saveConfiguration(MCPConfiguration(isEnabled: false, port: 0))
        let service = MCPService(editor: StubMCPEditorActions(), store: store)
        service.start()
        guard case .running(_) = service.status else {
            Issue.record("Expected the MCP server to be running")
            return
        }

        ViewHost.render(MCPSettingsView(service: service))

        service.stop()
    }

    @Test func rendersFailedServer() {
        let service = MCPService(editor: StubMCPEditorActions(), store: FailingTokenMCPStore())
        service.regenerateToken()
        #expect(service.status == .failed("Token store unavailable"))

        ViewHost.render(MCPSettingsView(service: service))
    }

    @Test func hostsSettingsInWindow() {
        let service = makeService()

        ViewHost.hostInWindow(MCPSettingsView(service: service))

        #expect(service.configuration.port == MCPConfiguration.default.port)
        #expect(service.status == .stopped)
    }

}
