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

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return record("fillers")
        case .splitAtPlayhead: return record("split")
        case .deleteSelectedClip: return record("delete")
        case .moveSelectedClipLeft, .moveSelectedClipRight: return record("move")
        case .trimSelectedLeading, .trimSelectedTrailing: return record("trim")
        case .undo: return record("undo")
        case .redo: return record("redo")
        case .showCaptions, .hideCaptions: return record("captions")
        case .transcribeSelectedAsset: return record("transcribe")
        case .inspectTimeline: return .answered(timelineDescription())
        case .inspectMedia: return .answered(mediaDescription())
        case .inspectTranscript: return .answered(transcriptDescription())
        default: return .skipped("Not stubbed.")
        }
    }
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

    @Test func malformedRequestLineGetsABadRequestReply() async throws {
        let server = MCPHTTPServer()
        let port = try server.start(port: 0) { _ in
            .plainText("unused", status: 200, reason: "OK")
        }
        defer { server.stop() }

        let clientSocket = socket(AF_INET, SOCK_STREAM, 0)
        try #require(clientSocket >= 0)
        defer { close(clientSocket) }
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(clientSocket, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        let connectResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { rawPointer in
                connect(clientSocket, rawPointer, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        #expect(connectResult == 0)
        let request = Data("POST\r\n\r\n".utf8)
        let sent = request.withUnsafeBytes { rawBuffer in
            send(clientSocket, rawBuffer.baseAddress, rawBuffer.count, 0)
        }
        #expect(sent == request.count)

        var buffer = [UInt8](repeating: 0, count: 4096)
        var replyData = Data()
        while true {
            let received = read(clientSocket, &buffer, buffer.count)
            guard received > 0 else { break }
            replyData.append(contentsOf: buffer[0..<received])
        }
        let reply = String(decoding: replyData, as: UTF8.self)
        #expect(reply.hasPrefix("HTTP/1.1 400 Bad Request"))
        #expect(reply.contains("Malformed request line."))
    }

    private func post(port: UInt16, body: String, token: String?) async throws -> [String: Any]? {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/mcp")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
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
