import Foundation
import Testing
@testable import EditReady

final class StubServerEditorActions: AgentEditorActions {
    var executedCommands: [String] = []

    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }

    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }

    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }

    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { record("move") }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        record("trim")
    }

    func undo() async -> AgentActionOutcome { record("undo") }

    func redo() async -> AgentActionOutcome { record("redo") }

    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { record("captions") }

    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func timelineDescription() -> String { "Timeline: server stub." }

    func mediaDescription() -> String { "Media pool: server stub." }

    func transcriptDescription() -> String { "Transcript: server stub." }
}

@Suite("MCP HTTP server")
@MainActor
struct MCPHTTPServerTests {
    private let editor = StubServerEditorActions()
    private let token = "integration-token"

    @Test func servesJSONRPCRequests() async throws {
        let router = MCPToolRouter(editor: editor, token: token)
        let server = MCPHTTPServer()
        let port = try server.start(port: 0) { request in
            await router.httpReply(for: request)
        }
        defer { server.stop() }
        #expect(port > 0)

        let initialize = try await post(
            port: port,
            body: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#,
            token: token
        )
        let initializeObject = try #require(initialize)
        let serverInfo = (initializeObject["result"] as? [String: Any])?["serverInfo"] as? [String: Any]
        #expect(serverInfo?["name"] as? String == "EditReady")

        let call = try await post(
            port: port,
            body: #"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"split_at_playhead"}}"#,
            token: token
        )
        let callObject = try #require(call)
        let result = callObject["result"] as? [String: Any]
        let content = result?["content"] as? [[String: Any]]
        #expect(content?.first?["text"] as? String == "Done: split_at_playhead.")
        #expect(editor.executedCommands == ["split"])
    }

    @Test func rejectsRequestsWithoutTheToken() async throws {
        let router = MCPToolRouter(editor: editor, token: token)
        let server = MCPHTTPServer()
        let port = try server.start(port: 0) { request in
            await router.httpReply(for: request)
        }
        defer { server.stop() }

        let response = try await post(
            port: port,
            body: #"{"jsonrpc":"2.0","id":1,"method":"ping"}"#,
            token: nil
        )
        #expect(response == nil)
    }

    private func post(port: UInt16, body: String, token: String?) async throws -> [String: Any]? {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/mcp")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = Data(body.utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode
        guard status == 200 else {
            #expect(status == 401)
            return nil
        }
        return try JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
