import Foundation
import OSLog

@MainActor
struct MCPToolRouter {
    static let serverName = "EditReady"
    static let serverVersion = "1.0"
    static let defaultProtocolVersion = "2025-03-26"
    static let supportedProtocolVersions = ["2025-03-26", "2024-11-05"]

    private static let logger = Logger(subsystem: "EditReady", category: "MCP")

    private let editor: any AgentEditorActions
    private let token: String

    init(editor: any AgentEditorActions, token: String) {
        self.editor = editor
        self.token = token
    }

    var tools: [MCPTool] { Self.makeTools() }

    func httpReply(for request: MCPHTTPRequest) async -> MCPHTTPReply {
        if request.method == "OPTIONS" {
            return .empty(
                status: 204,
                reason: "No Content",
                headers: [
                    "Allow": "POST, GET, DELETE, OPTIONS",
                    "Access-Control-Allow-Methods": "POST, GET, DELETE, OPTIONS",
                    "Access-Control-Allow-Headers": "Authorization, Content-Type, Mcp-Session-Id, MCP-Protocol-Version"
                ]
            )
        }
        if let origin = request.origin, !Self.isLocalOrigin(origin) {
            return .plainText("Origin not allowed.", status: 403, reason: "Forbidden")
        }
        guard Self.matches(request.authorization, expected: "Bearer \(token)") else {
            return .plainText(
                "Missing or invalid API token.",
                status: 401,
                reason: "Unauthorized"
            )
        }
        guard request.path.hasPrefix("/mcp") else {
            return .plainText("Not found.", status: 404, reason: "Not Found")
        }
        switch request.method {
        case "DELETE":
            return .empty(status: 200, reason: "OK")
        case "GET":
            return .plainText(
                "This server does not offer a standalone event stream. Use POST.",
                status: 405,
                reason: "Method Not Allowed"
            )
        case "POST":
            break
        default:
            return .plainText("Method not allowed.", status: 405, reason: "Method Not Allowed")
        }
        guard request.contentType?.contains("application/json") == true else {
            return .plainText("Use application/json.", status: 415, reason: "Unsupported Media Type")
        }
        guard let jsonRPCRequest = try? JSONDecoder().decode(JSONRPCRequest.self, from: request.body) else {
            let response = JSONRPCResponse.failure(id: nil, error: .parseError)
            return .json((try? JSONEncoder().encode(response)) ?? Data(), status: 200)
        }
        guard let response = await jsonRPCResponse(for: jsonRPCRequest) else {
            return .empty(status: 202, reason: "Accepted")
        }
        guard let data = try? JSONEncoder().encode(response) else {
            return .plainText("Response encoding failed.", status: 500, reason: "Internal Server Error")
        }
        return .json(data, headers: ["Mcp-Session-Id": UUID().uuidString])
    }

    func jsonRPCResponse(for request: JSONRPCRequest) async -> JSONRPCResponse? {
        guard !request.isNotification else { return nil }
        switch request.method {
        case "initialize":
            return .success(id: request.id, result: initializeResult(for: request.params))
        case "ping":
            return .success(id: request.id, result: .object([:]))
        case "tools/list":
            let tools = tools
            let result = JSONValue.object([
                "tools": .array(tools.compactMap { try? jsonValue(of: $0) })
            ])
            return .success(id: request.id, result: result)
        case "tools/call":
            return await toolCallResponse(for: request)
        default:
            return .failure(id: request.id, error: .methodNotFound)
        }
    }

    private func initializeResult(for params: JSONValue?) -> JSONValue {
        let requested = params?.objectValue?["protocolVersion"]?.stringValue
        let version = requested.flatMap { Self.supportedProtocolVersions.contains($0) ? $0 : nil }
            ?? Self.defaultProtocolVersion
        return .object([
            "protocolVersion": .string(version),
            "capabilities": .object([
                "tools": .object(["listChanged": .bool(false)])
            ]),
            "serverInfo": .object([
                "name": .string(Self.serverName),
                "version": .string(Self.serverVersion)
            ])
        ])
    }

    private func toolCallResponse(for request: JSONRPCRequest) async -> JSONRPCResponse {
        guard let parameters = request.params?.objectValue,
              let toolName = parameters["name"]?.stringValue else {
            return .failure(id: request.id, error: .invalidParams)
        }
        let arguments = parameters["arguments"]?.objectValue ?? [:]
        guard let result = await perform(tool: toolName, arguments: arguments) else {
            Self.logger.error("Unknown MCP tool: \(toolName, privacy: .public)")
            return .failure(
                id: request.id,
                error: JSONRPCError(code: -32602, message: "Unknown tool: \(toolName)")
            )
        }
        Self.logger.info("MCP tool \(toolName, privacy: .public) ran, error: \(result.isError)")
        guard let encoded = try? jsonValue(of: result) else {
            return .failure(id: request.id, error: .invalidParams)
        }
        return .success(id: request.id, result: encoded)
    }

    private func perform(tool name: String, arguments: [String: JSONValue]) async -> MCPToolResult? {
        switch name {
        case "inspect_timeline":
            return .text(editor.timelineDescription())
        case "inspect_media":
            return .text(editor.mediaDescription())
        case "inspect_transcript":
            return .text(editor.transcriptDescription())
        case "split_at_playhead":
            return describe(await editor.splitAtPlayhead(), tool: name)
        case "delete_selected_clip":
            return describe(await editor.deleteSelectedClip(), tool: name)
        case "move_selected_clip":
            guard let offset = arguments["offset"]?.intValue else {
                return .text("The offset argument must be a whole number.", isError: true)
            }
            return describe(await editor.moveSelectedClip(offset: offset), tool: name)
        case "trim_selected_clip":
            guard let edgeText = arguments["edge"]?.stringValue,
                  let edge = Self.edge(named: edgeText) else {
                return .text("The edge argument must be leading or trailing.", isError: true)
            }
            guard let seconds = arguments["seconds"]?.doubleValue,
                  seconds > 0,
                  seconds <= ParseModelAgentPlanUseCase.maximumTrimSeconds else {
                return .text("The seconds argument must be greater than 0 and at most 30.", isError: true)
            }
            let signedSeconds = edge == .trailing ? -seconds : seconds
            return describe(await editor.trimSelectedClip(edge: edge, by: signedSeconds), tool: name)
        case "remove_filler_words":
            return describe(await editor.removeFillerWordsFromTranscript(), tool: name)
        case "show_captions":
            return describe(editor.setCaptionsVisible(true), tool: name)
        case "hide_captions":
            return describe(editor.setCaptionsVisible(false), tool: name)
        case "transcribe_selected_asset":
            return describe(await editor.transcribeSelectedAsset(), tool: name)
        case "seek_playhead":
            guard let seconds = arguments["seconds"]?.doubleValue, seconds >= 0 else {
                return .text("The seconds argument must be zero or more.", isError: true)
            }
            return describe(editor.seekPlayhead(seconds: seconds), tool: name)
        case "split_at_time":
            guard let seconds = arguments["seconds"]?.doubleValue, seconds >= 0 else {
                return .text("The seconds argument must be zero or more.", isError: true)
            }
            return describe(await editor.splitAt(seconds: seconds), tool: name)
        case "add_title":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .text("The text argument is required.", isError: true)
            }
            return describe(await editor.addTitle(text: text), tool: name)
        case "select_clip":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .text("The index argument must be 1 or more.", isError: true)
            }
            return describe(editor.selectClip(at: index), tool: name)
        case "add_clip":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .text("The name argument is required.", isError: true)
            }
            return describe(await editor.addClip(named: mediaName), tool: name)
        case "add_audio":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .text("The name argument is required.", isError: true)
            }
            return describe(await editor.addAudio(named: mediaName), tool: name)
        case "set_title_text":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .text("The text argument is required.", isError: true)
            }
            return describe(await editor.setTitleText(text: text), tool: name)
        case "set_title_color":
            guard let rawColor = arguments["color"]?.stringValue,
                  let color = TitleColor(rawValue: rawColor.lowercased()) else {
                return .text("The color must be one of: white, black, red, orange, yellow, green, blue, purple, pink.", isError: true)
            }
            return describe(await editor.setTitleColor(named: color), tool: name)
        case "set_title_style":
            guard let rawStyle = arguments["style"]?.stringValue,
                  let style = MotionGraphicsStyle.allCases.first(where: {
                      $0.rawValue.lowercased() == rawStyle.lowercased()
                  }) else {
                return .text("The style must be one of: lowerThird, title, dataCard.", isError: true)
            }
            return describe(await editor.setTitleStyle(style: style), tool: name)
        case "set_clip_exposure":
            guard let value = arguments["value"]?.doubleValue else {
                return .text("The value argument is required.", isError: true)
            }
            return describe(await editor.setClipExposure(value: value), tool: name)
        case "set_clip_contrast":
            guard let value = arguments["value"]?.doubleValue else {
                return .text("The value argument is required.", isError: true)
            }
            return describe(await editor.setClipContrast(value: value), tool: name)
        case "set_clip_saturation":
            guard let value = arguments["value"]?.doubleValue else {
                return .text("The value argument is required.", isError: true)
            }
            return describe(await editor.setClipSaturation(value: value), tool: name)
        case "set_clip_temperature":
            guard let value = arguments["value"]?.doubleValue else {
                return .text("The value argument is required.", isError: true)
            }
            return describe(await editor.setClipTemperature(value: value), tool: name)
        case "reset_clip_color":
            return describe(await editor.resetClipColor(), tool: name)
        case "mark_in":
            return describe(await editor.markIn(), tool: name)
        case "mark_out":
            return describe(await editor.markOut(), tool: name)
        case "clear_range":
            return describe(await editor.clearRange(), tool: name)
        case "select_audio_clip":
            guard let track = arguments["track"]?.intValue, track >= 1,
                  let index = arguments["index"]?.intValue, index >= 1 else {
                return .text("The track and index arguments must be 1 or more.", isError: true)
            }
            return describe(editor.selectAudioClip(track: track, index: index), tool: name)
        case "move_selected_audio_clip":
            guard let seconds = arguments["seconds"]?.doubleValue else {
                return .text("The seconds argument is required.", isError: true)
            }
            return describe(await editor.moveSelectedAudioClip(seconds: seconds), tool: name)
        case "trim_selected_audio_clip":
            guard let rawEdge = arguments["edge"]?.stringValue,
                  let edge = [TimelineClipEdge.leading, .trailing].first(where: {
                      String(describing: $0) == rawEdge
                  }) else {
                return .text("The edge must be leading or trailing.", isError: true)
            }
            guard let seconds = arguments["seconds"]?.doubleValue, seconds > 0, seconds <= 30 else {
                return .text("The seconds argument must be more than 0 and at most 30.", isError: true)
            }
            return describe(await editor.trimSelectedAudioClip(edge: edge, seconds: seconds), tool: name)
        case "create_audio_track":
            return describe(await editor.createAudioTrack(), tool: name)
        case "delete_audio_track":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .text("The index argument must be 1 or more.", isError: true)
            }
            return describe(await editor.deleteAudioTrack(index: index), tool: name)
        case "detect_scenes":
            return describe(await editor.detectScenes(), tool: name)
        case "match_color_to_clip":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .text("The index argument must be 1 or more.", isError: true)
            }
            return describe(await editor.matchColorToClip(index: index), tool: name)
        case "clean_up_speech":
            let kind: SpeechCleanupKind?
            if let rawKind = arguments["kind"]?.stringValue, rawKind.lowercased() != "all" {
                guard let parsedKind = SpeechCleanupKind(rawValue: rawKind.lowercased()) else {
                    return .text("The kind must be filler, pause, retake or all.", isError: true)
                }
                kind = parsedKind
            } else {
                kind = nil
            }
            let pacing: SpeechPacing
            if let rawPace = arguments["pace"]?.stringValue {
                guard let parsedPace = SpeechPacing(rawValue: rawPace.lowercased()) else {
                    return .text("The pace must be natural, tight or relaxed.", isError: true)
                }
                pacing = parsedPace
            } else {
                pacing = .natural
            }
            return describe(await editor.cleanUpSpeech(kind: kind, pacing: pacing), tool: name)
        case "select_media":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .text("The index argument must be 1 or more.", isError: true)
            }
            return describe(editor.selectMedia(at: index), tool: name)
        case "remove_media":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .text("The name argument is required.", isError: true)
            }
            return describe(await editor.removeMedia(named: mediaName), tool: name)
        case "delete_word":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .text("The text argument is required.", isError: true)
            }
            return describe(await editor.deleteWordMatching(text: text), tool: name)
        case "undo":
            return describe(await editor.undo(), tool: name)
        case "redo":
            return describe(await editor.redo(), tool: name)
        default:
            return nil
        }
    }

    private func describe(_ outcome: AgentActionOutcome, tool: String) -> MCPToolResult {
        switch outcome {
        case .performed:
            return .text("Done: \(tool).")
        case .skipped(let reason):
            return .text("Not done: \(reason)", isError: true)
        case .answered(let text):
            return .text(text)
        }
    }

    private static func edge(named name: String) -> TimelineClipEdge? {
        switch name {
        case "leading": return .leading
        case "trailing": return .trailing
        default: return nil
        }
    }

    private static func isLocalOrigin(_ origin: String) -> Bool {
        guard let url = URL(string: origin), let host = url.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }

    private static func matches(_ candidate: String?, expected: String) -> Bool {
        guard let candidate else { return false }
        let given = Array(candidate.utf8)
        let wanted = Array(expected.utf8)
        guard given.count == wanted.count else { return false }
        var difference: UInt8 = 0
        for (lhs, rhs) in zip(given, wanted) {
            difference |= lhs ^ rhs
        }
        return difference == 0
    }

}
