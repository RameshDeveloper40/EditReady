import Foundation

extension MCPToolRouter {
    static func schema(
        properties: [String: JSONValue] = [:],
        required: [String] = []
    ) -> JSONValue {
        .object([
            "type": .string("object"),
            "properties": .object(properties),
            "required": .array(required.map { .string($0) }),
            "additionalProperties": .bool(false)
        ])
    }

    static func stringProperty(_ description: String, values: [String]? = nil) -> JSONValue {
        var property: [String: JSONValue] = [
            "type": .string("string"),
            "description": .string(description)
        ]
        if let values {
            property["enum"] = .array(values.map { .string($0) })
        }
        return .object(property)
    }

    static func makeTools() -> [MCPTool] {
        [
            MCPTool(
                name: "inspect_timeline",
                description: "Read the current timeline: clip order, durations, titles and caption cues.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "inspect_media",
                description: "List the media pool assets with names and durations.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "inspect_transcript",
                description: "Read the transcript of the project assets.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "split_at_playhead",
                description: "Split the clip under the playhead.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "delete_selected_clip",
                description: "Delete the selected clip from the timeline. Undoable.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "move_selected_clip",
                description: "Move the selected clip one position left (negative) or right (positive).",
                inputSchema: schema(
                    properties: [
                        "offset": .object([
                            "type": .string("integer"),
                            "description": .string("Negative moves left, positive moves right.")
                        ])
                    ],
                    required: ["offset"]
                )
            ),
            MCPTool(
                name: "trim_selected_clip",
                description: "Trim seconds off the selected clip at one edge. At most 30 seconds.",
                inputSchema: schema(
                    properties: [
                        "edge": stringProperty("Which edge to trim.", values: ["leading", "trailing"]),
                        "seconds": .object([
                            "type": .string("number"),
                            "description": .string("Seconds to remove, greater than 0 and at most 30.")
                        ])
                    ],
                    required: ["edge", "seconds"]
                )
            ),
            MCPTool(
                name: "remove_filler_words",
                description: "Remove filler words from the transcript and the timeline. Undoable.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "show_captions",
                description: "Turn captions on.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "hide_captions",
                description: "Turn captions off.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "transcribe_selected_asset",
                description: "Transcribe the selected media asset.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "undo",
                description: "Undo the last edit.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "redo",
                description: "Redo the last undone edit.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "seek_playhead",
                description: "Move the playhead to a time in seconds.",
                inputSchema: schema(
                    properties: [
                        "seconds": .object([
                            "type": .string("number"),
                            "description": .string("Seconds from the start of the timeline.")
                        ])
                    ],
                    required: ["seconds"]
                )
            ),
            MCPTool(
                name: "split_at_time",
                description: "Move the playhead to a time and split the clip there.",
                inputSchema: schema(
                    properties: [
                        "seconds": .object([
                            "type": .string("number"),
                            "description": .string("Seconds from the start of the timeline.")
                        ])
                    ],
                    required: ["seconds"]
                )
            ),
            MCPTool(
                name: "add_title",
                description: "Add a title with the given text at the playhead.",
                inputSchema: schema(
                    properties: [
                        "text": .object([
                            "type": .string("string"),
                            "description": .string("The title text.")
                        ])
                    ],
                    required: ["text"]
                )
            ),
            MCPTool(
                name: "select_clip",
                description: "Select a clip by its 1-based position on the timeline.",
                inputSchema: schema(
                    properties: [
                        "index": .object([
                            "type": .string("integer"),
                            "description": .string("1-based clip position on the timeline.")
                        ])
                    ],
                    required: ["index"]
                )
            ),
            MCPTool(
                name: "add_clip",
                description: "Add a video clip from the media pool at the playhead.",
                inputSchema: schema(
                    properties: [
                        "name": .object([
                            "type": .string("string"),
                            "description": .string("Media item name or part of it.")
                        ])
                    ],
                    required: ["name"]
                )
            ),
            MCPTool(
                name: "add_audio",
                description: "Add an audio clip from the media pool at the playhead.",
                inputSchema: schema(
                    properties: [
                        "name": .object([
                            "type": .string("string"),
                            "description": .string("Media item name or part of it.")
                        ])
                    ],
                    required: ["name"]
                )
            ),
            MCPTool(
                name: "set_title_text",
                description: "Change the text of the selected or latest title.",
                inputSchema: schema(
                    properties: [
                        "text": .object([
                            "type": .string("string"),
                            "description": .string("The new title text.")
                        ])
                    ],
                    required: ["text"]
                )
            ),
            MCPTool(
                name: "set_title_color",
                description: "Change the text color of the selected or latest title.",
                inputSchema: schema(
                    properties: [
                        "color": .object([
                            "type": .string("string"),
                            "description": .string("white, black, red, orange, yellow, green, blue, purple or pink.")
                        ])
                    ],
                    required: ["color"]
                )
            ),
            MCPTool(
                name: "set_title_style",
                description: "Change the style of the selected or latest title.",
                inputSchema: schema(
                    properties: [
                        "style": .object([
                            "type": .string("string"),
                            "description": .string("lowerThird, title or dataCard.")
                        ])
                    ],
                    required: ["style"]
                )
            ),
            colorTool(
                name: "set_clip_exposure",
                description: "Set the exposure of the selected clip (-2 to 2)."
            ),
            colorTool(
                name: "set_clip_contrast",
                description: "Set the contrast of the selected clip (0 to 2)."
            ),
            colorTool(
                name: "set_clip_saturation",
                description: "Set the saturation of the selected clip (0 to 2)."
            ),
            colorTool(
                name: "set_clip_temperature",
                description: "Set the temperature of the selected clip (-100 to 100)."
            ),
            MCPTool(
                name: "reset_clip_color",
                description: "Reset the color correction of the selected clip.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "set_clip_speed",
                description: "Set the playback speed of the selected clip (0.01 to 16).",
                inputSchema: schema(
                    properties: [
                        "value": .object([
                            "type": .string("number"),
                            "description": .string("Playback speed multiplier.")
                        ])
                    ],
                    required: ["value"]
                )
            ),
            MCPTool(
                name: "set_clip_freeze_frame",
                description: "Freeze the selected clip on its first frame, or clear the freeze.",
                inputSchema: schema(
                    properties: [
                        "frozen": .object([
                            "type": .string("boolean"),
                            "description": .string("True freezes the clip. False clears the freeze.")
                        ])
                    ],
                    required: ["frozen"]
                )
            ),
            MCPTool(
                name: "mark_in",
                description: "Mark the in point of the export range at the playhead.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "mark_out",
                description: "Mark the out point of the export range at the playhead.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "clear_range",
                description: "Clear the export range.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "select_audio_clip",
                description: "Select an audio clip by 1-based track and position.",
                inputSchema: schema(
                    properties: [
                        "track": .object([
                            "type": .string("integer"),
                            "description": .string("1-based audio track number.")
                        ]),
                        "index": .object([
                            "type": .string("integer"),
                            "description": .string("1-based clip position on the track.")
                        ])
                    ],
                    required: ["track", "index"]
                )
            ),
            MCPTool(
                name: "move_selected_audio_clip",
                description: "Move the selected audio clip by a number of seconds.",
                inputSchema: schema(
                    properties: [
                        "seconds": .object([
                            "type": .string("number"),
                            "description": .string("Offset in seconds; may be negative.")
                        ])
                    ],
                    required: ["seconds"]
                )
            ),
            MCPTool(
                name: "trim_selected_audio_clip",
                description: "Trim the selected audio clip from an edge.",
                inputSchema: schema(
                    properties: [
                        "edge": .object([
                            "type": .string("string"),
                            "description": .string("leading or trailing.")
                        ]),
                        "seconds": .object([
                            "type": .string("number"),
                            "description": .string("Seconds to trim, more than 0 and at most 30.")
                        ])
                    ],
                    required: ["edge", "seconds"]
                )
            ),
            MCPTool(
                name: "create_audio_track",
                description: "Add an audio track to the timeline.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "delete_audio_track",
                description: "Delete an empty audio track by 1-based index.",
                inputSchema: schema(
                    properties: [
                        "index": .object([
                            "type": .string("integer"),
                            "description": .string("1-based audio track number.")
                        ])
                    ],
                    required: ["index"]
                )
            ),
            MCPTool(
                name: "detect_scenes",
                description: "Detect scene changes in the selected clip and split it.",
                inputSchema: schema()
            ),
            MCPTool(
                name: "match_color_to_clip",
                description: "Recolor the selected clip to match the look of another clip.",
                inputSchema: schema(
                    properties: [
                        "index": .object([
                            "type": .string("integer"),
                            "description": .string("1-based position of the reference clip.")
                        ])
                    ],
                    required: ["index"]
                )
            ),
            MCPTool(
                name: "clean_up_speech",
                description: "Cut fillers, long pauses or retakes using the transcript.",
                inputSchema: schema(
                    properties: [
                        "kind": .object([
                            "type": .string("string"),
                            "description": .string("filler, pause, retake or all. Defaults to all.")
                        ]),
                        "pace": .object([
                            "type": .string("string"),
                            "description": .string("natural, tight or relaxed. Defaults to natural.")
                        ])
                    ]
                )
            ),
            MCPTool(
                name: "select_media",
                description: "Select a media pool item by 1-based index.",
                inputSchema: schema(
                    properties: [
                        "index": .object([
                            "type": .string("integer"),
                            "description": .string("1-based media pool position.")
                        ])
                    ],
                    required: ["index"]
                )
            ),
            MCPTool(
                name: "remove_media",
                description: "Remove a media item from the project by name.",
                inputSchema: schema(
                    properties: [
                        "name": .object([
                            "type": .string("string"),
                            "description": .string("Media item name or part of it.")
                        ])
                    ],
                    required: ["name"]
                )
            ),
            MCPTool(
                name: "delete_word",
                description: "Cut every occurrence of a word from the transcript and timeline.",
                inputSchema: schema(
                    properties: [
                        "text": .object([
                            "type": .string("string"),
                            "description": .string("The word to cut.")
                        ])
                    ],
                    required: ["text"]
                )
            )
        ]
    }

    static func colorTool(name: String, description: String) -> MCPTool {
        MCPTool(
            name: name,
            description: description,
            inputSchema: schema(
                properties: [
                    "value": .object([
                        "type": .string("number"),
                        "description": .string("The correction value.")
                    ])
                ],
                required: ["value"]
            )
        )
    }
}
