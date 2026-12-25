import Foundation
import Testing
@testable import EditReady

@MainActor
private final class AnsweringMCPEditorActions: AgentEditorActions {
    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { .performed }
    func splitAtPlayhead() async -> AgentActionOutcome { .performed }
    func deleteSelectedClip() async -> AgentActionOutcome { .performed }
    func moveSelectedClip(offset: Int) async -> AgentActionOutcome { .performed }
    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome { .performed }
    func undo() async -> AgentActionOutcome { .answered("There is nothing to undo.") }
    func redo() async -> AgentActionOutcome { .performed }
    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome { .performed }
    func transcribeSelectedAsset() async -> AgentActionOutcome { .performed }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return await removeFillerWordsFromTranscript()
        case .splitAtPlayhead: return await splitAtPlayhead()
        case .deleteSelectedClip: return await deleteSelectedClip()
        case .moveSelectedClipLeft: return await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight: return await moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds): return await trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds): return await trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo: return await undo()
        case .redo: return await redo()
        case .showCaptions: return setCaptionsVisible(true)
        case .hideCaptions: return setCaptionsVisible(false)
        case .transcribeSelectedAsset: return await transcribeSelectedAsset()
        case .inspectTimeline, .inspectMedia, .inspectTranscript, .seekPlayhead, .splitAtTime,
             .addTitle, .selectClip, .addClip, .addAudio, .setTitleText, .setTitleColor,
             .setTitleStyle, .setClipExposure, .setClipContrast, .setClipSaturation,
             .setClipTemperature, .resetClipColor, .applyColorCorrectionPreset, .addMarker, .deleteMarker, .setClipSpeed, .setClipFreezeFrame, .markIn, .markOut, .clearRange,
             .selectAudioClip, .moveSelectedAudioClip, .trimSelectedAudioClip,
             .createAudioTrack, .deleteAudioTrack, .detectScenes, .matchColorToClip,
             .cleanUpSpeech, .selectMedia, .removeMedia, .deleteWord:
            return .performed
        }
    }
}

@Suite("MCP tool router argument handling")
@MainActor
struct MCPToolRouterArgumentTests {
    private let editor = StubMCPEditorActions()
    private var router: MCPToolRouter { MCPToolRouter(editor: editor, token: "secret-token") }

    private func jsonRPCRequest(
        method: String,
        id: JSONValue? = .number(1),
        params: JSONValue? = nil
    ) -> JSONRPCRequest {
        JSONRPCRequest(jsonrpc: "2.0", id: id, method: method, params: params)
    }

    private func call(_ name: String, _ arguments: [String: JSONValue] = [:]) async throws -> MCPToolResult {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(
                method: "tools/call",
                params: .object(["name": .string(name), "arguments": .object(arguments)])
            )
        )
        let result = try #require(response?.result)
        return try JSONDecoder().decode(MCPToolResult.self, from: JSONEncoder().encode(result))
    }

    @Test func malformedArgumentsAreRejectedWithoutEditing() async throws {
        let invalidCalls: [(name: String, arguments: [String: JSONValue])] = [
            ("move_selected_clip", [:]),
            ("move_selected_clip", ["offset": .string("left")]),
            ("trim_selected_clip", ["edge": .string("middle"), "seconds": .number(2)]),
            ("trim_selected_clip", ["edge": .string("trailing")]),
            ("trim_selected_clip", ["edge": .string("trailing"), "seconds": .number(0)]),
            ("trim_selected_clip", ["edge": .string("trailing"), "seconds": .number(31)]),
            ("seek_playhead", [:]),
            ("seek_playhead", ["seconds": .number(-1)]),
            ("split_at_time", ["seconds": .number(-1)]),
            ("add_title", ["text": .string("   ")]),
            ("select_clip", ["index": .number(0)]),
            ("add_clip", [:]),
            ("add_audio", ["name": .string("")]),
            ("set_title_text", ["text": .string(" ")]),
            ("set_title_color", ["color": .string("teal")]),
            ("set_title_style", ["style": .string("cinematic")]),
            ("set_clip_exposure", [:]),
            ("set_clip_contrast", [:]),
            ("set_clip_saturation", [:]),
            ("set_clip_temperature", [:]),
            ("select_audio_clip", ["track": .number(0), "index": .number(1)]),
            ("select_audio_clip", ["track": .number(1)]),
            ("move_selected_audio_clip", [:]),
            ("trim_selected_audio_clip", ["edge": .string("middle"), "seconds": .number(1)]),
            ("trim_selected_audio_clip", ["edge": .string("leading"), "seconds": .number(0)]),
            ("trim_selected_audio_clip", ["edge": .string("leading"), "seconds": .number(31)]),
            ("delete_audio_track", ["index": .number(0)]),
            ("match_color_to_clip", [:]),
            ("clean_up_speech", ["kind": .string("noise")]),
            ("clean_up_speech", ["pace": .string("warp")]),
            ("select_media", [:]),
            ("remove_media", ["name": .string("")]),
            ("delete_word", [:])
        ]

        for invalidCall in invalidCalls {
            let result = try await call(invalidCall.name, invalidCall.arguments)
            if !result.isError {
                Issue.record("\(invalidCall.name) \(invalidCall.arguments) should be rejected")
            }
        }
        #expect(editor.executedCommands.isEmpty)
    }

    @Test func validArgumentsReachTheEditor() async throws {
        _ = try await call("trim_selected_clip", ["edge": .string("leading"), "seconds": .number(2)])
        _ = try await call("trim_selected_audio_clip", ["edge": .string("leading"), "seconds": .number(2)])
        _ = try await call("set_title_color", ["color": .string("RED")])
        _ = try await call("set_title_style", ["style": .string("LOWERTHIRD")])
        _ = try await call("clean_up_speech", ["kind": .string("all"), "pace": .string("tight")])

        #expect(editor.executedCommands == [
            "trim-leading-2.0",
            "trimAudio-leading-2.0",
            "titleColor-red",
            "titleStyle-lowerThird",
            "cleanup-all-tight"
        ])
    }

    @Test func answeredOutcomesAreReturnedAsPlainText() async throws {
        let answeringRouter = MCPToolRouter(editor: AnsweringMCPEditorActions(), token: "secret-token")
        let response = await answeringRouter.jsonRPCResponse(
            for: jsonRPCRequest(
                method: "tools/call",
                params: .object(["name": .string("undo"), "arguments": .object([:])])
            )
        )
        let result = try #require(response?.result)
        let decoded = try JSONDecoder().decode(MCPToolResult.self, from: JSONEncoder().encode(result))

        #expect(decoded.content.first?.text == "There is nothing to undo.")
        #expect(!decoded.isError)
    }

    @Test func toolCallWithoutANameIsInvalidParams() async {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(method: "tools/call", params: .object([:]))
        )

        #expect(response?.error?.code == -32602)
        #expect(response?.result == nil)
    }

    @Test func optionsPreflightSkipsAuthAndAllowsMethods() async {
        let reply = await router.httpReply(
            for: MCPHTTPRequest(method: "OPTIONS", path: "/mcp", headers: [:], body: Data())
        )

        #expect(reply.status == 204)
        #expect(reply.headers["Allow"]?.contains("POST") == true)
        #expect(reply.body.isEmpty)
    }

    @Test func originWithoutAHostIsRejected() async {
        let reply = await router.httpReply(
            for: MCPHTTPRequest(
                method: "POST",
                path: "/mcp",
                headers: ["authorization": "Bearer secret-token", "origin": "not a url"],
                body: Data()
            )
        )

        #expect(reply.status == 403)
    }

    @Test func loopbackOriginIsAccepted() async {
        let reply = await router.httpReply(
            for: MCPHTTPRequest(
                method: "POST",
                path: "/mcp",
                headers: [
                    "authorization": "Bearer secret-token",
                    "origin": "http://127.0.0.1:8080",
                    "content-type": "application/json"
                ],
                body: Data(#"{"jsonrpc":"2.0","id":1,"method":"ping"}"#.utf8)
            )
        )

        #expect(reply.status == 200)
    }

    @Test func pathPrefixIsMatched() async {
        let reply = await router.httpReply(
            for: MCPHTTPRequest(
                method: "POST",
                path: "/mcp/session",
                headers: [
                    "authorization": "Bearer secret-token",
                    "content-type": "application/json"
                ],
                body: Data(#"{"jsonrpc":"2.0","id":1,"method":"ping"}"#.utf8)
            )
        )

        #expect(reply.status == 200)
    }
}
