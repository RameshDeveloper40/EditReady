import Foundation
import Testing
@testable import EditReady

@MainActor
private final class StubMCPServiceEditor: AgentEditorActions {
    var executedCommands: [String] = []

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }
    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }
    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record("move") }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome { record("trim") }
    func undo() async -> AgentActionOutcome { record("undo") }
    func redo() async -> AgentActionOutcome { record("redo") }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record("captions") }
    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return await removeFillerWordsFromTranscript()
        case .splitAtPlayhead: return await splitAtPlayhead()
        case .deleteSelectedClip: return await deleteSelectedClip()
        case .moveSelectedClipLeft: return await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight: return await moveSelectedClip(offset: 1)
        case .trimSelectedLeading, .trimSelectedTrailing: return await trimSelectedClip(edge: .leading, by: 1)
        case .undo: return await undo()
        case .redo: return await redo()
        case .showCaptions: return setCaptionsVisible(true)
        case .hideCaptions: return setCaptionsVisible(false)
        case .transcribeSelectedAsset: return await transcribeSelectedAsset()
        default: return .skipped("Not stubbed.")
        }
    }
}

private struct MCPStubFailure: LocalizedError {
    var errorDescription: String? { "MCP stub failure" }
}

final class StubMCPConfigurationStoreForService: MCPConfigurationStore {
    var configuration = MCPConfiguration(isEnabled: false, port: 0)
    var token: String?
    var savedConfigurations: [MCPConfiguration] = []
    var savedTokens: [String] = []
    var loadConfigurationError: Error?
    var saveConfigurationError: Error?
    var saveTokenError: Error?

    func loadConfiguration() throws -> MCPConfiguration {
        if let loadConfigurationError { throw loadConfigurationError }
        return configuration
    }

    func saveConfiguration(_ configuration: MCPConfiguration) throws {
        if let saveConfigurationError { throw saveConfigurationError }
        savedConfigurations.append(configuration)
        self.configuration = configuration
    }

    func loadToken() throws -> String? {
        token
    }

    func saveToken(_ token: String) throws {
        if let saveTokenError { throw saveTokenError }
        savedTokens.append(token)
        self.token = token
    }
}

@Suite("MCP service")
@MainActor
struct MCPServiceTests {
    private let editor = StubMCPServiceEditor()

    private func makeService(store: StubMCPConfigurationStoreForService) -> MCPService {
        MCPService(editor: editor, store: store)
    }

    private func runningPort(of service: MCPService) -> UInt16? {
        guard case .running(let port) = service.status else { return nil }
        return port
    }

    @Test func initLoadsStoredConfigurationAndToken() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: false, port: 9100)
        store.token = "stored-token"

        let service = makeService(store: store)

        #expect(service.configuration == MCPConfiguration(isEnabled: false, port: 9100))
        #expect(service.token == "stored-token")
        #expect(service.status == .stopped)
        #expect(store.savedTokens.isEmpty)
    }

    @Test func initGeneratesAndSavesTokenWhenMissing() {
        let store = StubMCPConfigurationStoreForService()

        let service = makeService(store: store)

        #expect(service.token.count == 64)
        #expect(!service.token.contains("-"))
        #expect(store.savedTokens == [service.token])
        #expect(store.token == service.token)
    }

    @Test func initGeneratesTokenWhenStoredTokenIsEmpty() {
        let store = StubMCPConfigurationStoreForService()
        store.token = ""

        let service = makeService(store: store)

        #expect(!service.token.isEmpty)
        #expect(store.savedTokens == [service.token])
    }

    @Test func initFallsBackToDefaultConfigurationWhenLoadFails() {
        let store = StubMCPConfigurationStoreForService()
        store.loadConfigurationError = MCPStubFailure()

        let service = makeService(store: store)

        #expect(service.configuration == .default)
    }

    @Test func endpointCommandAndJSONUsePortAndToken() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: false, port: 9200)
        store.token = "secret-token"
        let service = makeService(store: store)

        #expect(service.endpointURL == "http://127.0.0.1:9200/mcp")
        #expect(service.claudeCodeCommand.contains("claude mcp add --transport http editready"))
        #expect(service.claudeCodeCommand.contains("http://127.0.0.1:9200/mcp"))
        #expect(service.claudeCodeCommand.contains("Authorization: Bearer secret-token"))
        #expect(service.jsonConfiguration.contains("\"url\": \"http://127.0.0.1:9200/mcp\""))
        #expect(service.jsonConfiguration.contains("\"Authorization\": \"Bearer secret-token\""))
        #expect(service.jsonConfiguration.contains("\"editready\""))
    }

    @Test func statusTitlesDescribeEachState() {
        #expect(MCPService.Status.stopped.title == "Stopped")
        #expect(MCPService.Status.running(port: 8765).title == "Running on 127.0.0.1:8765")
        #expect(MCPService.Status.failed("nope").title == "Failed: nope")
    }

    @Test func startIfEnabledStartsOnAnEphemeralPort() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: true, port: 0)
        let service = makeService(store: store)
        defer { service.stop() }

        service.startIfEnabled()

        #expect(runningPort(of: service) != nil)
        #expect((runningPort(of: service) ?? 0) > 0)
    }

    @Test func startIfEnabledDoesNothingWhenDisabled() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: false, port: 0)
        let service = makeService(store: store)

        service.startIfEnabled()

        #expect(service.status == .stopped)
    }

    @Test func startIfEnabledDoesNotRestartARunningServer() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: true, port: 0)
        let service = makeService(store: store)
        defer { service.stop() }
        service.startIfEnabled()
        let firstPort = runningPort(of: service)

        service.startIfEnabled()

        #expect(runningPort(of: service) == firstPort)
    }

    @Test func setEnabledPersistsAndControlsTheServer() {
        let store = StubMCPConfigurationStoreForService()
        let service = makeService(store: store)
        defer { service.stop() }

        service.setEnabled(true)
        #expect(store.savedConfigurations.last?.isEnabled == true)
        #expect(runningPort(of: service) != nil)

        service.setEnabled(false)
        #expect(store.savedConfigurations.last?.isEnabled == false)
        #expect(service.status == .stopped)
    }

    @Test func setPortRestartsTheServerWhenEnabled() {
        let store = StubMCPConfigurationStoreForService()
        let service = makeService(store: store)
        defer { service.stop() }
        service.setEnabled(true)
        let ephemeralPort = runningPort(of: service)
        #expect(ephemeralPort != nil)

        service.setPort(ephemeralPort ?? 0)

        #expect(service.configuration.port == ephemeralPort)
        #expect(runningPort(of: service) != nil)
    }

    @Test func runningServiceAnswersToolRequests() async throws {
        let store = StubMCPConfigurationStoreForService()
        let service = makeService(store: store)
        defer { service.stop() }
        service.setEnabled(true)
        let port = try #require(runningPort(of: service))

        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/mcp")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(service.token)", forHTTPHeaderField: "Authorization")
        request.httpBody = Data(
            #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"split_at_playhead"}}"#.utf8
        )
        let (data, response) = try await URLSession.shared.data(for: request)

        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let result = object?["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        #expect(content?.first?["text"] as? String == "Done: split_at_playhead.")
        #expect(editor.executedCommands == ["split"])
    }

    @Test func setPortIgnoresTheCurrentPort() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: false, port: 8765)
        let service = makeService(store: store)

        service.setPort(8765)

        #expect(store.savedConfigurations.isEmpty)
    }

    @Test func setPortPersistsWhileStopped() {
        let store = StubMCPConfigurationStoreForService()
        let service = makeService(store: store)

        service.setPort(9400)

        #expect(service.configuration.port == 9400)
        #expect(store.savedConfigurations == [MCPConfiguration(isEnabled: false, port: 9400)])
        #expect(service.status == .stopped)
    }

    @Test func setPortFailureReportsStatus() {
        let store = StubMCPConfigurationStoreForService()
        store.saveConfigurationError = MCPStubFailure()
        let service = makeService(store: store)

        service.setPort(9400)

        #expect(service.status == .failed("MCP stub failure"))
    }

    @Test func regenerateTokenSavesAndRestartsWhenEnabled() {
        let store = StubMCPConfigurationStoreForService()
        store.configuration = MCPConfiguration(isEnabled: true, port: 0)
        let service = makeService(store: store)
        defer { service.stop() }
        service.startIfEnabled()
        let oldToken = service.token

        service.regenerateToken()

        #expect(service.token != oldToken)
        #expect(store.savedTokens.last == service.token)
        #expect(runningPort(of: service) != nil)
    }

    @Test func regenerateTokenReportsSaveFailure() {
        let store = StubMCPConfigurationStoreForService()
        store.saveTokenError = MCPStubFailure()
        let service = makeService(store: store)

        service.regenerateToken()

        #expect(service.status == .failed("MCP stub failure"))
    }

    @Test func startReportsBindFailureWhenPortIsTaken() {
        let firstStore = StubMCPConfigurationStoreForService()
        firstStore.configuration = MCPConfiguration(isEnabled: false, port: 0)
        let first = makeService(store: firstStore)
        first.start()
        defer { first.stop() }
        let takenPort = runningPort(of: first)
        #expect(takenPort != nil)

        let secondStore = StubMCPConfigurationStoreForService()
        secondStore.configuration = MCPConfiguration(isEnabled: false, port: takenPort ?? 0)
        let second = makeService(store: secondStore)
        second.start()

        guard case .failed(let message) = second.status else {
            Issue.record("Expected a bind failure, got \(second.status)")
            return
        }
        #expect(!message.isEmpty)
        second.stop()
    }

    @Test func stopIsIdempotent() {
        let store = StubMCPConfigurationStoreForService()
        let service = makeService(store: store)

        service.stop()
        service.stop()

        #expect(service.status == .stopped)
    }
}
