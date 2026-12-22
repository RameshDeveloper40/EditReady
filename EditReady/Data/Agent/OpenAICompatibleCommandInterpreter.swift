import Foundation

nonisolated enum AgentInterpretationError: LocalizedError, Equatable {
    case notConfigured
    case requestFailed(statusCode: Int, detail: String?)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Set your model endpoint and model name in agent settings. Remote endpoints also need an API key."
        case .requestFailed(let statusCode, let detail):
            if let detail {
                return "The model request failed (\(statusCode)): \(detail)"
            }
            return "The model request failed with status \(statusCode)."
        case .emptyResponse:
            return "The model returned an empty reply."
        }
    }
}

nonisolated struct OpenAICompatibleCommandInterpreter: AgentCommandInterpreting {
    static let systemPrompt = """
    You turn editing requests into a strict JSON plan for a video editor. \
    Reply with JSON only, shaped exactly like {"commands": [{"type": "<command>"}], "reply": "<optional short answer>"}. \
    Add "reply" whenever a sentence back to the user helps: greetings, questions, or a note about what you did. \
    Always answer in the user's language, and never claim an edit happened unless its command is listed. \
    Allowed command types: removeFillerWords, splitAtPlayhead, deleteSelectedClip, \
    moveSelectedClipLeft, moveSelectedClipRight, trimSelectedLeading, trimSelectedTrailing, \
    undo, redo, showCaptions, hideCaptions, transcribeSelectedAsset, \
    inspectTimeline, inspectMedia, inspectTranscript, \
    seekPlayhead, splitAtTime, addTitle, selectClip, addClip, addAudio, \
    setTitleText, setTitleColor, setTitleStyle, \
    setClipExposure, setClipContrast, setClipSaturation, setClipTemperature, resetClipColor, \
    markIn, markOut, clearRange, \
    selectAudioClip, moveSelectedAudioClip, trimSelectedAudioClip, createAudioTrack, deleteAudioTrack, detectScenes, \
    matchColorToClip, cleanUpSpeech, selectMedia, removeMedia, deleteWord. \
    trimSelectedLeading and trimSelectedTrailing require a positive "seconds" number of at most 30. \
    seekPlayhead and splitAtTime require a non-negative "seconds" number. \
    addTitle requires "text". selectClip requires a 1-based "index". \
    addClip and addAudio require "name" of a media item that exists in the project; inspectMedia first when you are unsure what media exists. \
    setTitleText requires "text". setTitleColor requires "color" (white, black, red, orange, yellow, green, blue, purple, pink). \
    setTitleStyle requires "style" (lowerThird, title, dataCard). The title commands edit the selected title, or the latest title when none is selected; addTitle selects the title it adds. \
    setClipExposure (-2 to 2), setClipContrast (0 to 2), setClipSaturation (0 to 2) and setClipTemperature (-100 to 100) require "value" and edit the selected clip; resetClipColor restores it. \
    markIn, markOut and clearRange set or clear the export range; they take no fields. \
    selectAudioClip requires 1-based "track" and "index"; moveSelectedAudioClip requires "seconds" (may be negative); \
    trimSelectedAudioClip requires "edge" (leading or trailing) and positive "seconds" up to 30; deleteAudioTrack requires 1-based "index"; \
    createAudioTrack and detectScenes take no fields. \
    matchColorToClip requires a 1-based "index" of the reference clip and recolors the selected clip to match it. \
    cleanUpSpeech optionally takes "kind" (filler, pause, retake or all) and "pace" (natural, tight or relaxed) and cuts those parts using the transcript. \
    selectMedia requires a 1-based "index" into the media pool; transcribeSelectedAsset needs a selected media item. \
    removeMedia requires "name" and deletes that media from the project; it refuses media still used on the timeline. \
    For speech cleanup: inspectTranscript first, then deleteWord (requires "text") for any hesitation or repeated word you judge as noise in any language, and cleanUpSpeech for pauses and retakes. Only delete a word when it is noise everywhere it appears; keep words that carry meaning in context. \
    When cleaning speech, read the transcript as whole sentences first, keep one complete take when the speaker restarts, and leave natural breaths between sentences. \
    For multi-step edits, list several commands in order: seekPlayhead then splitAtTime repeats as needed. \
    Use only the listed commands and never invent fields.
    """

    private let configuration: AgentModelConfiguration
    private let httpClient: any HTTPDataClient

    init(configuration: AgentModelConfiguration, httpClient: any HTTPDataClient) {
        self.configuration = configuration
        self.httpClient = httpClient
    }

    func interpret(prompt: String) async throws -> AgentPlan {
        guard let endpoint = configuration.endpoint,
              let modelName = configuration.trimmedModelName,
              configuration.trimmedAPIKey != nil || !configuration.requiresAPIKey else {
            throw AgentInterpretationError.notConfigured
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        if let apiKey = configuration.trimmedAPIKey {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            ChatCompletionRequest(
                model: modelName,
                temperature: configuration.normalizedTemperature,
                messages: [
                    ChatCompletionRequest.Message(role: "system", content: Self.systemPrompt),
                    ChatCompletionRequest.Message(role: "user", content: prompt)
                ]
            )
        )
        let (data, response) = try await httpClient.data(for: request)
        guard (200...299).contains(response.statusCode) else {
            throw AgentInterpretationError.requestFailed(
                statusCode: response.statusCode,
                detail: Self.detail(from: data)
            )
        }
        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content, !content.isEmpty else {
            throw AgentInterpretationError.emptyResponse
        }
        return try ParseModelAgentPlanUseCase().execute(content)
    }

    private static func detail(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        return object["detail"] as? String ?? object["message"] as? String
    }
}

private nonisolated struct ChatCompletionRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    struct ResponseFormat: Encodable {
        let type: String
    }

    let model: String
    let temperature: Double
    let messages: [Message]
    let responseFormat = ResponseFormat(type: "json_object")

    enum CodingKeys: String, CodingKey {
        case model
        case messages
        case temperature
        case responseFormat = "response_format"
    }
}

private nonisolated struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        let message: Message
    }

    struct Message: Decodable {
        let content: String?
    }

    let choices: [Choice]
}
