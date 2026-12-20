import Foundation

nonisolated protocol HTTPDataClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

nonisolated struct URLSessionHTTPDataClient: HTTPDataClient {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AgentGenerationError.invalidResponse
        }
        return (data, httpResponse)
    }
}

nonisolated enum AgentGenerationError: LocalizedError, Equatable {
    case invalidEndpoint
    case invalidResponse
    case requestFailed(statusCode: Int, detail: String?)
    case generationFailed(detail: String?)
    case noArtifactURL
    case downloadFailed(statusCode: Int)
    case generationTimedOut

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint:
            return "Set a valid generation agent endpoint URL in generation settings."
        case .invalidResponse:
            return "The generation agent returned an unexpected response."
        case .requestFailed(let statusCode, let detail):
            if let detail {
                return "Generation request failed (\(statusCode)): \(detail)"
            }
            return "Generation request failed with status \(statusCode)."
        case .generationFailed(let detail):
            if let detail {
                return "Generation failed: \(detail)"
            }
            return "Generation failed."
        case .noArtifactURL:
            return "The generation finished but returned no media file."
        case .downloadFailed(let statusCode):
            return "Could not download the generated media (status \(statusCode))."
        case .generationTimedOut:
            return "The generation agent did not finish in time."
        }
    }
}

nonisolated struct AgentProviderConfiguration: Equatable, Sendable {
    let serviceName: String
    let endpointURL: URL
    let apiKey: String?
    let modelID: String?

    init(serviceName: String, endpointURL: URL, apiKey: String? = nil, modelID: String? = nil) {
        self.serviceName = serviceName
        self.endpointURL = endpointURL
        self.apiKey = apiKey
        self.modelID = modelID
    }
}

nonisolated struct AgentGenerationProvider: VideoGenerationProvider, ImageGenerationProvider, MusicGenerationProvider, SpeechGenerationProvider {
    let providerName: String
    private let configuration: AgentProviderConfiguration
    private let httpClient: any HTTPDataClient
    private let downloadDirectory: URL
    private let pollInterval: Duration
    private let pollTimeout: Duration

    init(
        configuration: AgentProviderConfiguration,
        httpClient: any HTTPDataClient,
        downloadDirectory: URL,
        pollInterval: Duration = .seconds(2),
        pollTimeout: Duration = .seconds(600)
    ) {
        providerName = configuration.serviceName
        self.configuration = configuration
        self.httpClient = httpClient
        self.downloadDirectory = downloadDirectory
        self.pollInterval = pollInterval
        self.pollTimeout = pollTimeout
    }

    func generateVideo(_ request: VideoGenerationRequest) async throws -> GenerationArtifact {
        let input = GenerationInput(
            capability: .video,
            prompt: request.prompt,
            text: nil,
            duration: request.duration,
            width: nil,
            height: nil,
            voice: nil,
            model: configuration.modelID
        )
        return try await generate(input: input, capability: .video)
    }

    func generateImage(_ request: ImageGenerationRequest) async throws -> GenerationArtifact {
        let input = GenerationInput(
            capability: .image,
            prompt: request.prompt,
            text: nil,
            duration: nil,
            width: request.width,
            height: request.height,
            voice: nil,
            model: configuration.modelID
        )
        return try await generate(input: input, capability: .image)
    }

    func generateMusic(_ request: MusicGenerationRequest) async throws -> GenerationArtifact {
        let input = GenerationInput(
            capability: .music,
            prompt: request.prompt,
            text: nil,
            duration: request.duration,
            width: nil,
            height: nil,
            voice: nil,
            model: configuration.modelID
        )
        return try await generate(input: input, capability: .music)
    }

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        let input = GenerationInput(
            capability: .speech,
            prompt: nil,
            text: request.text,
            duration: nil,
            width: nil,
            height: nil,
            voice: request.voiceIdentifier,
            model: configuration.modelID
        )
        return try await generate(input: input, capability: .speech)
    }

    private func generate(input: GenerationInput, capability: GenerationCapability) async throws -> GenerationArtifact {
        let submitted = try await submit(input: input)
        let statusData: Data?
        do {
            statusData = try await waitForCompletion(submitted)
        } catch is CancellationError {
            await cancel(submitted)
            throw CancellationError()
        }
        let artifactURL = try await fetchArtifactURL(
            submitted,
            capability: capability,
            statusData: statusData
        )
        let localURL = try await download(from: artifactURL, capability: capability)
        return GenerationArtifact(capability: capability, fileURL: localURL)
    }

    private func makeRequest(url: URL, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let apiKey = configuration.apiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func submit(input: GenerationInput) async throws -> SubmittedGeneration {
        var request = makeRequest(url: configuration.endpointURL, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(input)
        let (data, response) = try await httpClient.data(for: request)
        guard (200...299).contains(response.statusCode) else {
            throw AgentGenerationError.requestFailed(
                statusCode: response.statusCode,
                detail: GenerationResponseParser.detail(from: data)
            )
        }
        let queued = try? JSONDecoder().decode(QueuedGeneration.self, from: data)
        if let queued, queued.responseURL != nil || queued.statusURL != nil {
            return .queued(responseURL: queued.responseURL, statusURL: queued.statusURL, cancelURL: queued.cancelURL)
        }
        return .immediate(data)
    }

    private func waitForCompletion(_ submitted: SubmittedGeneration) async throws -> Data? {
        guard case .queued(_, let statusURL, _) = submitted, let statusURL else { return nil }
        let deadline = ContinuousClock.now + pollTimeout
        while true {
            try Task.checkCancellation()
            let (data, response) = try await httpClient.data(for: makeRequest(url: statusURL))
            guard (200...299).contains(response.statusCode) else {
                throw AgentGenerationError.requestFailed(
                    statusCode: response.statusCode,
                    detail: GenerationResponseParser.detail(from: data)
                )
            }
            let status = try JSONDecoder().decode(GenerationStatus.self, from: data)
            let normalized = status.status.lowercased()
            if GenerationStatus.completedStates.contains(normalized) {
                return data
            }
            if GenerationStatus.failedStates.contains(normalized) {
                throw AgentGenerationError.generationFailed(detail: status.status)
            }
            try ensureWithin(deadline)
            try await Task.sleep(for: pollInterval)
        }
    }

    private func cancel(_ submitted: SubmittedGeneration) async {
        guard case .queued(_, _, let cancelURL) = submitted, let cancelURL else { return }
        let request = makeRequest(url: cancelURL, method: "PUT")
        let client = httpClient
        await Task { _ = try? await client.data(for: request) }.value
    }

    private func fetchArtifactURL(
        _ submitted: SubmittedGeneration,
        capability: GenerationCapability,
        statusData: Data?
    ) async throws -> URL {
        switch submitted {
        case .immediate(let resultData):
            return try GenerationResponseParser.artifactURL(from: resultData, capability: capability)
        case .queued(let responseURL, _, _):
            if let responseURL {
                return try await pollForArtifact(at: responseURL, capability: capability)
            }
            guard let statusData else { throw AgentGenerationError.invalidResponse }
            return try GenerationResponseParser.artifactURL(from: statusData, capability: capability)
        }
    }

    private func pollForArtifact(at url: URL, capability: GenerationCapability) async throws -> URL {
        let deadline = ContinuousClock.now + pollTimeout
        while true {
            try Task.checkCancellation()
            let (data, response) = try await httpClient.data(for: makeRequest(url: url))
            guard (200...299).contains(response.statusCode) else {
                throw AgentGenerationError.requestFailed(
                    statusCode: response.statusCode,
                    detail: GenerationResponseParser.detail(from: data)
                )
            }
            if let artifact = try? GenerationResponseParser.artifactURL(from: data, capability: capability) {
                return artifact
            }
            if let status = try? JSONDecoder().decode(GenerationStatus.self, from: data) {
                if GenerationStatus.failedStates.contains(status.status.lowercased()) {
                    throw AgentGenerationError.generationFailed(detail: status.status)
                }
                try ensureWithin(deadline)
                try await Task.sleep(for: pollInterval)
                continue
            }
            return try GenerationResponseParser.artifactURL(from: data, capability: capability)
        }
    }

    private func ensureWithin(_ deadline: ContinuousClock.Instant) throws {
        guard ContinuousClock.now < deadline else {
            throw AgentGenerationError.generationTimedOut
        }
    }

    private func download(from remoteURL: URL, capability: GenerationCapability) async throws -> URL {
        let (data, response) = try await httpClient.data(for: makeRequest(url: remoteURL))
        guard (200...299).contains(response.statusCode) else {
            throw AgentGenerationError.downloadFailed(statusCode: response.statusCode)
        }
        try FileManager.default.createDirectory(at: downloadDirectory, withIntermediateDirectories: true)
        let fileExtension = GenerationResponseParser.fileExtension(
            for: capability,
            remoteURL: remoteURL,
            contentType: response.value(forHTTPHeaderField: "Content-Type")
        )
        let destination = downloadDirectory.appendingPathComponent("\(UUID().uuidString).\(fileExtension)")
        try data.write(to: destination, options: .atomic)
        return destination
    }
}

private nonisolated struct GenerationInput: Encodable {
    let capability: String
    let prompt: String?
    let text: String?
    let duration: TimeInterval?
    let width: Int?
    let height: Int?
    let voice: String?
    let model: String?

    init(
        capability: GenerationCapability,
        prompt: String?,
        text: String?,
        duration: TimeInterval?,
        width: Int?,
        height: Int?,
        voice: String?,
        model: String?
    ) {
        self.capability = capability.rawValue
        self.prompt = prompt
        self.text = text
        self.duration = duration
        self.width = width
        self.height = height
        self.voice = voice
        self.model = model
    }
}

private nonisolated enum SubmittedGeneration {
    case queued(responseURL: URL?, statusURL: URL?, cancelURL: URL?)
    case immediate(Data)
}

private nonisolated struct QueuedGeneration: Decodable {
    let responseURL: URL?
    let statusURL: URL?
    let cancelURL: URL?

    enum CodingKeys: String, CodingKey {
        case responseURL = "response_url"
        case statusURL = "status_url"
        case cancelURL = "cancel_url"
    }
}

private nonisolated struct GenerationStatus: Decodable {
    static let completedStates: Set<String> = ["completed", "succeeded", "done"]
    static let failedStates: Set<String> = ["failed", "error", "cancelled", "canceled"]

    let status: String
}
