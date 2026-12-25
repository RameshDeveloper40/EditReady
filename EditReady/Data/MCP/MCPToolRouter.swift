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
        guard let decoded = decodeCommand(name: name, arguments: arguments) else { return nil }
        switch decoded {
        case .command(let command):
            let outcome = await editor.perform(command)
            return describe(outcome, tool: name)
        case .rejected(let message):
            return .text(message, isError: true)
        }
    }

    private enum DecodeResult {
        case command(AgentCommand)
        case rejected(String)
    }

    private func decodeCommand(name: String, arguments: [String: JSONValue]) -> DecodeResult? {
        switch name {
        case "inspect_timeline":
            return .command(.inspectTimeline)
        case "inspect_media":
            return .command(.inspectMedia)
        case "inspect_transcript":
            return .command(.inspectTranscript)
        case "split_at_playhead":
            return .command(.splitAtPlayhead)
        case "delete_selected_clip":
            return .command(.deleteSelectedClip)
        case "move_selected_clip":
            guard let offset = arguments["offset"]?.intValue else {
                return .rejected("The offset argument must be a whole number.")
            }
            return .command(offset < 0 ? .moveSelectedClipLeft : .moveSelectedClipRight)
        case "trim_selected_clip":
            guard let edgeText = arguments["edge"]?.stringValue,
                  let edge = Self.edge(named: edgeText) else {
                return .rejected("The edge argument must be leading or trailing.")
            }
            guard let seconds = arguments["seconds"]?.doubleValue,
                  seconds > 0,
                  seconds <= ParseModelAgentPlanUseCase.maximumTrimSeconds else {
                return .rejected("The seconds argument must be greater than 0 and at most 30.")
            }
            return .command(edge == .trailing ? .trimSelectedTrailing(seconds: seconds) : .trimSelectedLeading(seconds: seconds))
        case "remove_filler_words":
            return .command(.removeFillerWords)
        case "show_captions":
            return .command(.showCaptions)
        case "hide_captions":
            return .command(.hideCaptions)
        case "transcribe_selected_asset":
            return .command(.transcribeSelectedAsset)
        case "seek_playhead":
            guard let seconds = arguments["seconds"]?.doubleValue, seconds >= 0 else {
                return .rejected("The seconds argument must be zero or more.")
            }
            return .command(.seekPlayhead(seconds: seconds))
        case "split_at_time":
            guard let seconds = arguments["seconds"]?.doubleValue, seconds >= 0 else {
                return .rejected("The seconds argument must be zero or more.")
            }
            return .command(.splitAtTime(seconds: seconds))
        case "add_title":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .rejected("The text argument is required.")
            }
            return .command(.addTitle(text: text))
        case "select_clip":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .rejected("The index argument must be 1 or more.")
            }
            return .command(.selectClip(index: index))
        case "add_clip":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .rejected("The name argument is required.")
            }
            return .command(.addClip(named: mediaName))
        case "add_audio":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .rejected("The name argument is required.")
            }
            return .command(.addAudio(named: mediaName))
        case "set_title_text":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .rejected("The text argument is required.")
            }
            return .command(.setTitleText(text: text))
        case "set_title_color":
            guard let rawColor = arguments["color"]?.stringValue,
                  let color = TitleColor(rawValue: rawColor.lowercased()) else {
                return .rejected("The color must be one of: white, black, red, orange, yellow, green, blue, purple, pink.")
            }
            return .command(.setTitleColor(color: color))
        case "set_title_style":
            guard let rawStyle = arguments["style"]?.stringValue,
                  let style = MotionGraphicsStyle.allCases.first(where: {
                      $0.rawValue.lowercased() == rawStyle.lowercased()
                  }) else {
                return .rejected("The style must be one of: lowerThird, title, dataCard.")
            }
            return .command(.setTitleStyle(style: style))
        case "set_clip_exposure":
            guard let value = arguments["value"]?.doubleValue else {
                return .rejected("The value argument is required.")
            }
            return .command(.setClipExposure(value: value))
        case "set_clip_contrast":
            guard let value = arguments["value"]?.doubleValue else {
                return .rejected("The value argument is required.")
            }
            return .command(.setClipContrast(value: value))
        case "set_clip_saturation":
            guard let value = arguments["value"]?.doubleValue else {
                return .rejected("The value argument is required.")
            }
            return .command(.setClipSaturation(value: value))
        case "set_clip_temperature":
            guard let value = arguments["value"]?.doubleValue else {
                return .rejected("The value argument is required.")
            }
            return .command(.setClipTemperature(value: value))
        case "reset_clip_color":
            return .command(.resetClipColor)
        case "set_clip_speed":
            guard let value = arguments["value"]?.doubleValue else {
                return .rejected("The value argument is required.")
            }
            guard value > 0 else {
                return .rejected("Speed must be greater than zero.")
            }
            return .command(.setClipSpeed(value: value))
        case "set_clip_freeze_frame":
            guard let frozen = arguments["frozen"]?.boolValue else {
                return .rejected("The frozen argument is required.")
            }
            return .command(.setClipFreezeFrame(frozen: frozen))
        case "mark_in":
            return .command(.markIn)
        case "mark_out":
            return .command(.markOut)
        case "clear_range":
            return .command(.clearRange)
        case "select_audio_clip":
            guard let track = arguments["track"]?.intValue, track >= 1,
                  let index = arguments["index"]?.intValue, index >= 1 else {
                return .rejected("The track and index arguments must be 1 or more.")
            }
            return .command(.selectAudioClip(track: track, index: index))
        case "move_selected_audio_clip":
            guard let seconds = arguments["seconds"]?.doubleValue else {
                return .rejected("The seconds argument is required.")
            }
            return .command(.moveSelectedAudioClip(seconds: seconds))
        case "trim_selected_audio_clip":
            guard let rawEdge = arguments["edge"]?.stringValue,
                  let edge = [TimelineClipEdge.leading, .trailing].first(where: {
                      String(describing: $0) == rawEdge
                  }) else {
                return .rejected("The edge must be leading or trailing.")
            }
            guard let seconds = arguments["seconds"]?.doubleValue, seconds > 0, seconds <= 30 else {
                return .rejected("The seconds argument must be more than 0 and at most 30.")
            }
            return .command(.trimSelectedAudioClip(edge: edge, seconds: seconds))
        case "create_audio_track":
            return .command(.createAudioTrack)
        case "delete_audio_track":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .rejected("The index argument must be 1 or more.")
            }
            return .command(.deleteAudioTrack(index: index))
        case "detect_scenes":
            return .command(.detectScenes)
        case "match_color_to_clip":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .rejected("The index argument must be 1 or more.")
            }
            return .command(.matchColorToClip(index: index))
        case "clean_up_speech":
            let kind: SpeechCleanupKind?
            if let rawKind = arguments["kind"]?.stringValue, rawKind.lowercased() != "all" {
                guard let parsedKind = SpeechCleanupKind(rawValue: rawKind.lowercased()) else {
                    return .rejected("The kind must be filler, pause, retake or all.")
                }
                kind = parsedKind
            } else {
                kind = nil
            }
            let pacing: SpeechPacing
            if let rawPace = arguments["pace"]?.stringValue {
                guard let parsedPace = SpeechPacing(rawValue: rawPace.lowercased()) else {
                    return .rejected("The pace must be natural, tight or relaxed.")
                }
                pacing = parsedPace
            } else {
                pacing = .natural
            }
            return .command(.cleanUpSpeech(kind: kind, pacing: pacing))
        case "select_media":
            guard let index = arguments["index"]?.intValue, index >= 1 else {
                return .rejected("The index argument must be 1 or more.")
            }
            return .command(.selectMedia(index: index))
        case "remove_media":
            guard let mediaName = arguments["name"]?.stringValue, !mediaName.isEmpty else {
                return .rejected("The name argument is required.")
            }
            return .command(.removeMedia(named: mediaName))
        case "delete_word":
            guard let text = arguments["text"]?.stringValue,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .rejected("The text argument is required.")
            }
            return .command(.deleteWord(text: text))
        case "undo":
            return .command(.undo)
        case "redo":
            return .command(.redo)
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
