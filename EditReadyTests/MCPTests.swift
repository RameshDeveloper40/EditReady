import Foundation
import Testing
@testable import EditReady

final class StubMCPEditorActions: AgentEditorActions {
    var executedCommands: [String] = []

    func importMedia(from urls: [URL]) async -> [MediaAsset] { [] }

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }

    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }

    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }

    func moveSelectedClip(offset: Int) async -> AgentActionOutcome {
        record(offset < 0 ? "moveLeft" : "moveRight")
    }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        record("trim-\(edge)-\(seconds)")
    }

    func undo() async -> AgentActionOutcome { record("undo") }

    func redo() async -> AgentActionOutcome { record("redo") }

    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome {
        record(visible ? "captionsOn" : "captionsOff")
    }

    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }

    func seekPlayhead(seconds: Double) -> AgentActionOutcome { record("seek-\(seconds)") }

    func splitAt(seconds: Double) async -> AgentActionOutcome { record("splitAt-\(seconds)") }

    func addTitle(text: String) async -> AgentActionOutcome { record("title-\(text)") }

    func selectClip(at index: Int) -> AgentActionOutcome { record("select-\(index)") }

    func addClip(named name: String) async -> AgentActionOutcome { record("clip-\(name)") }

    func addAudio(named name: String) async -> AgentActionOutcome { record("audio-\(name)") }

    func setTitleText(text: String) async -> AgentActionOutcome { record("titleText-\(text)") }

    func setTitleColor(named color: TitleColor) async -> AgentActionOutcome { record("titleColor-\(color.rawValue)") }

    func setTitleStyle(style: MotionGraphicsStyle) async -> AgentActionOutcome { record("titleStyle-\(style.rawValue)") }

    func setClipExposure(value: Double) async -> AgentActionOutcome { record("exposure-\(value)") }

    func setClipContrast(value: Double) async -> AgentActionOutcome { record("contrast-\(value)") }

    func setClipSaturation(value: Double) async -> AgentActionOutcome { record("saturation-\(value)") }

    func setClipTemperature(value: Double) async -> AgentActionOutcome { record("temperature-\(value)") }

    func resetClipColor() async -> AgentActionOutcome { record("resetColor") }
    func applyColorCorrectionPreset(_ preset: ColorCorrectionPreset) async -> AgentActionOutcome { record("applyColorCorrectionPreset") }
    func addMarkerAtPlayhead(name: String) async -> AgentActionOutcome { record("addMarker") }
    func deleteMarker(at index: Int) async -> AgentActionOutcome { record("deleteMarker") }
    func setClipSpeed(value: Double) async -> AgentActionOutcome { record("speed-\(value)") }
    func setClipFreezeFrame(frozen: Bool) async -> AgentActionOutcome { record("freeze-\(frozen)") }

    func markIn() async -> AgentActionOutcome { record("markIn") }

    func markOut() async -> AgentActionOutcome { record("markOut") }

    func clearRange() async -> AgentActionOutcome { record("clearRange") }

    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome { record("selectAudio-\(track)-\(index)") }

    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome { record("moveAudio-\(seconds)") }

    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome { record("trimAudio-\(edge)-\(seconds)") }

    func createAudioTrack() async -> AgentActionOutcome { record("createAudioTrack") }

    func deleteAudioTrack(index: Int) async -> AgentActionOutcome { record("deleteAudioTrack-\(index)") }

    func detectScenes() async -> AgentActionOutcome { record("detectScenes") }

    func matchColorToClip(index: Int) async -> AgentActionOutcome { record("matchColor-\(index)") }

    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome { record("cleanup-\(kind?.rawValue ?? "all")-\(pacing.rawValue)") }

    func selectMedia(at index: Int) -> AgentActionOutcome { record("selectMedia-\(index)") }

    func removeMedia(named name: String) async -> AgentActionOutcome { record("removeMedia-\(name)") }

    func deleteWordMatching(text: String) async -> AgentActionOutcome { record("deleteWord-\(text)") }

    func timelineDescription() -> String { "Timeline: stub." }

    func mediaDescription() -> String { "Media pool: stub." }

    func transcriptDescription() -> String { "Transcript: stub." }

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
        case .inspectTimeline: return .answered(timelineDescription())
        case .inspectMedia: return .answered(mediaDescription())
        case .inspectTranscript: return .answered(transcriptDescription())
        case .seekPlayhead(let seconds): return seekPlayhead(seconds: seconds)
        case .splitAtTime(let seconds): return await splitAt(seconds: seconds)
        case .addTitle(let text): return await addTitle(text: text)
        case .selectClip(let index): return selectClip(at: index)
        case .addClip(let name): return await addClip(named: name)
        case .addAudio(let name): return await addAudio(named: name)
        case .setTitleText(let text): return await setTitleText(text: text)
        case .setTitleColor(let color): return await setTitleColor(named: color)
        case .setTitleStyle(let style): return await setTitleStyle(style: style)
        case .setClipExposure(let value): return await setClipExposure(value: value)
        case .setClipContrast(let value): return await setClipContrast(value: value)
        case .setClipSaturation(let value): return await setClipSaturation(value: value)
        case .setClipTemperature(let value): return await setClipTemperature(value: value)
        case .resetClipColor: return await resetClipColor()
        case .applyColorCorrectionPreset(let preset): return await applyColorCorrectionPreset(preset)
        case .addMarker(let name): return await addMarkerAtPlayhead(name: name)
        case .deleteMarker(let index): return await deleteMarker(at: index)
        case .setClipSpeed(let value): return await setClipSpeed(value: value)
        case .setClipFreezeFrame(let frozen): return await setClipFreezeFrame(frozen: frozen)
        case .markIn: return await markIn()
        case .markOut: return await markOut()
        case .clearRange: return await clearRange()
        case .selectAudioClip(let track, let index): return selectAudioClip(track: track, index: index)
        case .moveSelectedAudioClip(let seconds): return await moveSelectedAudioClip(seconds: seconds)
        case .trimSelectedAudioClip(let edge, let seconds): return await trimSelectedAudioClip(edge: edge, seconds: seconds)
        case .createAudioTrack: return await createAudioTrack()
        case .deleteAudioTrack(let index): return await deleteAudioTrack(index: index)
        case .detectScenes: return await detectScenes()
        case .matchColorToClip(let index): return await matchColorToClip(index: index)
        case .cleanUpSpeech(let kind, let pacing): return await cleanUpSpeech(kind: kind, pacing: pacing)
        case .selectMedia(let index): return selectMedia(at: index)
        case .removeMedia(let name): return await removeMedia(named: name)
        case .deleteWord(let text): return await deleteWordMatching(text: text)
        }
    }
}

@Suite("MCP protocol")
struct MCPProtocolTests {
    @Test func jsonValueRoundTripsEveryCase() throws {
        let value = JSONValue.object([
            "string": .string("hello"),
            "number": .number(2.5),
            "bool": .bool(true),
            "array": .array([.string("a"), .null]),
            "null": .null
        ])

        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)

        #expect(decoded == value)
        #expect(decoded.objectValue?["number"]?.doubleValue == 2.5)
        #expect(decoded.objectValue?["string"]?.stringValue == "hello")
    }

    @Test func jsonRPCRequestDecodesNotificationsAndCalls() throws {
        let notification = try JSONDecoder().decode(
            JSONRPCRequest.self,
            from: Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)
        )
        let call = try JSONDecoder().decode(
            JSONRPCRequest.self,
            from: Data(#"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"undo"}}"#.utf8)
        )

        #expect(notification.isNotification)
        #expect(!call.isNotification)
        #expect(call.id == .number(7))
        #expect(call.params?.objectValue?["name"]?.stringValue == "undo")
    }

    @Test func jsonRPCResponseOmitsTheUnusedField() throws {
        let response = JSONRPCResponse.failure(id: .number(3), error: .methodNotFound)
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(response)) as? [String: Any] ?? [:]

        #expect(object["error"] != nil)
        #expect(object["result"] == nil)
        #expect(object["id"] as? Int == 3)
    }

    @Test func toolResultEncodesTextContent() throws {
        let result = MCPToolResult.text("Not done: nothing selected.", isError: true)
        let decoded = try JSONDecoder().decode(
            MCPToolResult.self,
            from: JSONEncoder().encode(result)
        )

        #expect(decoded.isError)
        #expect(decoded.content == [.init(type: "text", text: "Not done: nothing selected.")])
    }

    @Test func configurationDefaultsToEnabledOnAFreshInstall() throws {
        let defaults = UserDefaults(suiteName: "MCPTests.\(UUID().uuidString)")!
        let store = LocalMCPConfigurationStore(defaults: defaults)
        let configuration = try store.loadConfiguration()

        #expect(configuration.isEnabled)
        #expect(configuration.port == MCPConfiguration.default.port)
    }

    @Test func savedConfigurationWinsOverTheDefault() throws {
        let defaults = UserDefaults(suiteName: "MCPTests.\(UUID().uuidString)")!
        let store = LocalMCPConfigurationStore(defaults: defaults)
        try store.saveConfiguration(MCPConfiguration(isEnabled: false, port: 9100))

        let configuration = try store.loadConfiguration()

        #expect(!configuration.isEnabled)
        #expect(configuration.port == 9100)
    }
}

@Suite("MCP tool router")
@MainActor
struct MCPToolRouterTests {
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

    @Test func initializeEchoesSupportedProtocolVersion() async {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(
                method: "initialize",
                params: .object(["protocolVersion": .string("2024-11-05")])
            )
        )
        let result = response?.result?.objectValue

        #expect(result?["protocolVersion"]?.stringValue == "2024-11-05")
        #expect(result?["serverInfo"]?.objectValue?["name"]?.stringValue == "EditReady")
        #expect(result?["capabilities"]?.objectValue?["tools"] != nil)
    }

    @Test func initializeFallsBackForUnknownProtocolVersion() async {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(
                method: "initialize",
                params: .object(["protocolVersion": .string("1999-01-01")])
            )
        )

        #expect(
            response?.result?.objectValue?["protocolVersion"]?.stringValue
                == MCPToolRouter.defaultProtocolVersion
        )
    }

    @Test func listsEveryToolWithSchema() async throws {
        let response = await router.jsonRPCResponse(for: jsonRPCRequest(method: "tools/list"))
        let tools = try #require(response?.result?.objectValue?["tools"]?.arrayValueForTests)

        let names = tools.compactMap { $0.objectValue?["name"]?.stringValue }
        #expect(names == [
            "inspect_timeline", "inspect_media", "inspect_transcript",
            "split_at_playhead", "delete_selected_clip", "move_selected_clip",
            "trim_selected_clip", "remove_filler_words", "show_captions",
            "hide_captions", "transcribe_selected_asset", "undo", "redo",
            "seek_playhead", "split_at_time", "add_title", "select_clip",
            "add_clip", "add_audio", "set_title_text", "set_title_color", "set_title_style",
            "set_clip_exposure", "set_clip_contrast", "set_clip_saturation", "set_clip_temperature",
            "reset_clip_color", "set_clip_speed", "set_clip_freeze_frame", "mark_in", "mark_out", "clear_range",
            "select_audio_clip", "move_selected_audio_clip", "trim_selected_audio_clip",
            "create_audio_track", "delete_audio_track", "detect_scenes", "match_color_to_clip",
            "clean_up_speech", "select_media", "remove_media", "delete_word"
        ])
        for tool in tools {
            #expect(tool.objectValue?["inputSchema"]?.objectValue?["type"]?.stringValue == "object")
        }
    }

    @Test func inspectToolsAnswerWithEditorDescriptions() async throws {
        #expect(try await call("inspect_timeline").content.first?.text == "Timeline: stub.")
        #expect(try await call("inspect_media").content.first?.text == "Media pool: stub.")
        #expect(try await call("inspect_transcript").content.first?.text == "Transcript: stub.")
    }

    @Test func editToolsRunOnTheEditor() async throws {
        _ = try await call("split_at_playhead")
        _ = try await call("delete_selected_clip")
        _ = try await call("move_selected_clip", ["offset": .number(-1)])
        _ = try await call("trim_selected_clip", ["edge": .string("trailing"), "seconds": .number(2)])
        _ = try await call("remove_filler_words")
        _ = try await call("show_captions")
        _ = try await call("hide_captions")
        _ = try await call("transcribe_selected_asset")
        _ = try await call("undo")
        _ = try await call("redo")
        _ = try await call("seek_playhead", ["seconds": .number(3)])
        _ = try await call("split_at_time", ["seconds": .number(4)])
        _ = try await call("add_title", ["text": .string("Hello")])
        _ = try await call("select_clip", ["index": .number(1)])
        _ = try await call("add_clip", ["name": .string("Beach")])
        _ = try await call("add_audio", ["name": .string("Music")])
        _ = try await call("set_title_text", ["text": .string("New")])
        _ = try await call("set_title_color", ["color": .string("red")])
        _ = try await call("set_title_style", ["style": .string("lowerThird")])
        _ = try await call("set_clip_exposure", ["value": .number(0.5)])
        _ = try await call("set_clip_contrast", ["value": .number(1.2)])
        _ = try await call("set_clip_saturation", ["value": .number(0.8)])
        _ = try await call("set_clip_temperature", ["value": .number(25)])
        _ = try await call("reset_clip_color")
        _ = try await call("set_clip_speed", ["value": .number(2)])
        _ = try await call("set_clip_freeze_frame", ["frozen": .bool(true)])
        _ = try await call("mark_in")
        _ = try await call("mark_out")
        _ = try await call("clear_range")
        _ = try await call("select_audio_clip", ["track": .number(1), "index": .number(2)])
        _ = try await call("move_selected_audio_clip", ["seconds": .number(-1.5)])
        _ = try await call("trim_selected_audio_clip", ["edge": .string("trailing"), "seconds": .number(2)])
        _ = try await call("create_audio_track")
        _ = try await call("delete_audio_track", ["index": .number(2)])
        _ = try await call("detect_scenes")
        _ = try await call("match_color_to_clip", ["index": .number(2)])
        _ = try await call("clean_up_speech", ["kind": .string("pause")])
        _ = try await call("select_media", ["index": .number(1)])
        _ = try await call("remove_media", ["name": .string("Old")])
        _ = try await call("delete_word", ["text": .string("um")])

        #expect(editor.executedCommands == [
            "split", "delete", "moveLeft", "trim-trailing--2.0",
            "fillers", "captionsOn", "captionsOff", "transcribe", "undo", "redo",
            "seek-3.0", "splitAt-4.0", "title-Hello", "select-1", "clip-Beach", "audio-Music",
            "titleText-New", "titleColor-red", "titleStyle-lowerThird",
            "exposure-0.5", "contrast-1.2", "saturation-0.8", "temperature-25.0",
            "resetColor", "speed-2.0", "freeze-true", "markIn", "markOut", "clearRange",
            "selectAudio-1-2", "moveAudio--1.5", "trimAudio-trailing-2.0",
            "createAudioTrack", "deleteAudioTrack-2", "detectScenes", "matchColor-2",
            "cleanup-pause-natural", "selectMedia-1", "removeMedia-Old", "deleteWord-um"
        ])
    }

    @Test func trimRejectsOutOfRangeSecondsWithoutEditing() async throws {
        let result = try await call(
            "trim_selected_clip",
            ["edge": .string("leading"), "seconds": .number(40)]
        )

        #expect(result.isError)
        #expect(editor.executedCommands.isEmpty)
    }

    @Test func trimRejectsUnknownEdgeWithoutEditing() async throws {
        let result = try await call(
            "trim_selected_clip",
            ["edge": .string("middle"), "seconds": .number(2)]
        )

        #expect(result.isError)
        #expect(editor.executedCommands.isEmpty)
    }

    @Test func moveRejectsNonIntegerOffsetWithoutEditing() async throws {
        let result = try await call("move_selected_clip", ["offset": .string("left")])

        #expect(result.isError)
        #expect(editor.executedCommands.isEmpty)
    }

    @Test func unknownToolIsAProtocolError() async {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(
                method: "tools/call",
                params: .object(["name": .string("drop_database")])
            )
        )

        #expect(response?.error?.code == -32602)
        #expect(response?.result == nil)
    }

    @Test func notificationsGetNoResponse() async {
        let response = await router.jsonRPCResponse(
            for: jsonRPCRequest(method: "notifications/initialized", id: nil)
        )

        #expect(response == nil)
    }

    @Test func pingAnswersEmptyResult() async {
        let response = await router.jsonRPCResponse(for: jsonRPCRequest(method: "ping"))

        #expect(response?.result == .object([:]))
    }

    @Test func unknownMethodIsAMethodNotFoundError() async {
        let response = await router.jsonRPCResponse(for: jsonRPCRequest(method: "resources/list"))

        #expect(response?.error?.code == -32601)
    }

    @Test func httpRejectsMissingOrWrongToken() async {
        let missing = await router.httpReply(for: httpRequest())
        let wrong = await router.httpReply(for: httpRequest(headers: ["authorization": "Bearer nope"]))

        #expect(missing.status == 401)
        #expect(wrong.status == 401)
    }

    @Test func httpRejectsForeignOrigin() async {
        let reply = await router.httpReply(
            for: httpRequest(headers: [
                "authorization": "Bearer secret-token",
                "origin": "https://evil.example.com"
            ])
        )

        #expect(reply.status == 403)
    }

    @Test func httpAcceptsLocalOrigin() async {
        let reply = await router.httpReply(
            for: httpRequest(headers: [
                "authorization": "Bearer secret-token",
                "origin": "http://localhost:3000",
                "content-type": "application/json"
            ], body: initializeBody)
        )

        #expect(reply.status == 200)
    }

    @Test func httpRejectsWrongMethodsAndPaths() async {
        let getReply = await router.httpReply(
            for: httpRequest(method: "GET", headers: authorizedHeaders)
        )
        let pathReply = await router.httpReply(
            for: httpRequest(path: "/other", headers: authorizedHeaders)
        )
        let deleteReply = await router.httpReply(
            for: httpRequest(method: "DELETE", headers: authorizedHeaders)
        )

        #expect(getReply.status == 405)
        #expect(pathReply.status == 404)
        #expect(deleteReply.status == 200)
    }

    @Test func httpRejectsNonJSONContentType() async {
        let reply = await router.httpReply(
            for: httpRequest(headers: ["authorization": "Bearer secret-token"])
        )

        #expect(reply.status == 415)
    }

    @Test func httpAnswersNotificationsWithAccepted() async {
        let reply = await router.httpReply(
            for: httpRequest(
                headers: authorizedHeaders,
                body: Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)
            )
        )

        #expect(reply.status == 202)
        #expect(reply.body.isEmpty)
    }

    @Test func httpReportsParseErrors() async {
        let reply = await router.httpReply(
            for: httpRequest(headers: authorizedHeaders, body: Data("not json".utf8))
        )
        let decoded = try? JSONDecoder().decode(JSONRPCResponse.self, from: reply.body)

        #expect(reply.status == 200)
        #expect(decoded?.error?.code == -32700)
    }

    private var authorizedHeaders: [String: String] {
        ["authorization": "Bearer secret-token", "content-type": "application/json"]
    }

    private var initializeBody: Data {
        Data(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26"}}"#.utf8)
    }

    private func httpRequest(
        method: String = "POST",
        path: String = "/mcp",
        headers: [String: String] = [:],
        body: Data = Data()
    ) -> MCPHTTPRequest {
        MCPHTTPRequest(method: method, path: path, headers: headers, body: body)
    }
}

private extension JSONValue {
    var arrayValueForTests: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }
}
