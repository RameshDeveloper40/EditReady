import Foundation
import Synchronization
import Testing
@testable import EditReady

enum StubHTTPError: Error {
    case noQueuedResponse
    case invalidResponse
}

final class StubHTTPDataClient: HTTPDataClient, Sendable {
    struct RecordedResponse: Sendable {
        let data: Data
        let statusCode: Int
        let headers: [String: String]
    }

    private struct State: Sendable {
        var queuedResponses: [RecordedResponse] = []
        var requests: [URLRequest] = []
    }

    private let state = Mutex(State())

    var requests: [URLRequest] {
        state.withLock { $0.requests }
    }

    func enqueue(json: String, statusCode: Int = 200) {
        enqueue(data: Data(json.utf8), statusCode: statusCode)
    }

    func enqueue(data: Data, statusCode: Int = 200, headers: [String: String] = [:]) {
        state.withLock {
            $0.queuedResponses.append(
                RecordedResponse(data: data, statusCode: statusCode, headers: headers)
            )
        }
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let response = try state.withLock { state -> RecordedResponse in
            state.requests.append(request)
            guard !state.queuedResponses.isEmpty else { throw StubHTTPError.noQueuedResponse }
            return state.queuedResponses.removeFirst()
        }
        guard let url = request.url,
              let httpResponse = HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: response.headers
              ) else {
            throw StubHTTPError.invalidResponse
        }
        return (response.data, httpResponse)
    }
}

private let queuedRequestJSON = """
{"response_url":"https://agent.example.com/requests/r1","status_url":"https://agent.example.com/requests/r1/status","cancel_url":"https://agent.example.com/requests/r1/cancel"}
"""

@Suite("Agent generation provider")
struct AgentGenerationProviderTests {
    private func makeProvider(
        downloadDirectory: URL,
        client: StubHTTPDataClient,
        pollInterval: Duration = .milliseconds(1)
    ) -> AgentGenerationProvider {
        AgentGenerationProvider(
            configuration: AgentProviderConfiguration(
                serviceName: "Test Agent",
                endpointURL: URL(fileURLWithPath: "/tmp/agent-endpoint"),

                apiKey: "test-key",
                modelID: "video-model"
            ),
            httpClient: client,
            downloadDirectory: downloadDirectory,
            pollInterval: pollInterval
        )
    }

    private func makeDownloadDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    @Test func generateVideoRunsQueueAndDownloadsArtifact() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"status":"in_progress"}"#)
        client.enqueue(json: #"{"status":"COMPLETED"}"#)
        client.enqueue(json: #"{"video":{"url":"https://cdn.example.com/clip.mp4?token=1"}}"#)
        client.enqueue(data: Data("video-bytes".utf8))

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateVideo(VideoGenerationRequest(prompt: "A wave", duration: 4))

        #expect(artifact.capability == .video)
        #expect(artifact.fileURL.pathExtension == "mp4")
        #expect(artifact.fileURL.deletingLastPathComponent().pathComponents == directory.pathComponents)
        #expect(try Data(contentsOf: artifact.fileURL) == Data("video-bytes".utf8))

        let requests = client.requests
        #expect(requests.count == 5)
        #expect(requests[0].httpMethod == "POST")
        #expect(requests[0].url == URL(fileURLWithPath: "/tmp/agent-endpoint"))
        #expect(requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        #expect(requests[0].value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(requests[1].url?.absoluteString == "https://agent.example.com/requests/r1/status")
        #expect(requests[3].url?.absoluteString == "https://agent.example.com/requests/r1")
        #expect(requests[4].url?.absoluteString == "https://cdn.example.com/clip.mp4?token=1")

        let body = try #require(requests[0].httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["capability"] as? String == "video")
        #expect(payload["prompt"] as? String == "A wave")
        #expect(payload["duration"] as? Double == 4)
        #expect(payload["model"] as? String == "video-model")
    }

    @Test func speechRequestSendsTextAndVoice() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"audio":{"url":"https://cdn.example.com/voice.mp3"}}"#)
        client.enqueue(data: Data("voice-bytes".utf8))

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateSpeech(SpeechGenerationRequest(text: "Hello there", voiceIdentifier: "warm"))

        #expect(artifact.capability == .speech)
        #expect(artifact.fileURL.pathExtension == "mp3")
        let body = try #require(client.requests[0].httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["capability"] as? String == "speech")
        #expect(payload["text"] as? String == "Hello there")
        #expect(payload["voice"] as? String == "warm")
    }

    @Test func noAPIKeyOmitsAuthorizationHeader() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"images":[{"url":"https://cdn.example.com/frame.png"}]}"#)
        client.enqueue(data: Data("image-bytes".utf8))
        let provider = AgentGenerationProvider(
            configuration: AgentProviderConfiguration(
                serviceName: "Test Agent",
                endpointURL: URL(fileURLWithPath: "/tmp/agent-endpoint")
            ),
            httpClient: client,
            downloadDirectory: directory,
            pollInterval: .milliseconds(1)
        )

        _ = try await provider.generateImage(ImageGenerationRequest(prompt: "A frame"))

        #expect(client.requests[0].value(forHTTPHeaderField: "Authorization") == nil)
        #expect(client.requests[0].url == URL(fileURLWithPath: "/tmp/agent-endpoint"))
    }

    @Test func submitFailureSurfacesAgentError() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"detail":"Invalid API key"}"#, statusCode: 401)

        await #expect(throws: AgentGenerationError.requestFailed(statusCode: 401, detail: "Invalid API key")) {
            try await makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)
                .generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func statusFailureSurfacesAgentError() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"detail":"Request not found"}"#, statusCode: 404)

        await #expect(throws: AgentGenerationError.requestFailed(statusCode: 404, detail: "Request not found")) {
            try await makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)
                .generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func failedStatusStopsPollingWithError() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"status":"FAILED"}"#)

        await #expect(throws: AgentGenerationError.generationFailed(detail: "FAILED")) {
            try await makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)
                .generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func resultWithoutMediaURLFails() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"status":"COMPLETED"}"#)
        client.enqueue(json: #"{"message":"ok"}"#)

        await #expect(throws: AgentGenerationError.noArtifactURL) {
            try await makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)
                .generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func statusOnlyJobCompletesFromStatusPayload() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"status_url":"https://agent.example.com/requests/r2/status"}"#)
        client.enqueue(
            json: #"{"status":"COMPLETED","video":{"url":"https://cdn.example.com/status-only.mp4"}}"#
        )
        client.enqueue(data: Data("status-only-bytes".utf8))

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateVideo(VideoGenerationRequest(prompt: "x"))

        #expect(artifact.fileURL.pathExtension == "mp4")
        #expect(try Data(contentsOf: artifact.fileURL) == Data("status-only-bytes".utf8))
        #expect(client.requests.count == 3)
    }

    @Test func responseOnlyJobPollsUntilArtifact() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"response_url":"https://agent.example.com/requests/r3"}"#)
        client.enqueue(json: #"{"status":"IN_PROGRESS"}"#)
        client.enqueue(json: #"{"status":"COMPLETED","video":{"url":"https://cdn.example.com/response-only.mp4"}}"#)
        client.enqueue(data: Data("response-only-bytes".utf8))

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateVideo(VideoGenerationRequest(prompt: "x"))

        #expect(artifact.fileURL.pathExtension == "mp4")
        #expect(client.requests.count == 4)
    }

    @Test func pollingTimesOutAndReportsFailure() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"status":"IN_PROGRESS"}"#)
        let provider = AgentGenerationProvider(
            configuration: AgentProviderConfiguration(
                serviceName: "Test Agent",
                endpointURL: URL(fileURLWithPath: "/tmp/agent-endpoint")
            ),
            httpClient: client,
            downloadDirectory: makeDownloadDirectory(),
            pollInterval: .milliseconds(1),
            pollTimeout: .zero
        )

        await #expect(throws: AgentGenerationError.generationTimedOut) {
            try await provider.generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func downloadSendsAuthAndUsesContentType() async throws {
        let directory = makeDownloadDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"images":[{"url":"https://cdn.example.com/media?id=1"}]}"#)
        client.enqueue(
            data: Data("image-bytes".utf8),
            headers: ["Content-Type": "image/png"]
        )

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateImage(ImageGenerationRequest(prompt: "x"))

        #expect(artifact.fileURL.pathExtension == "png")
        #expect(client.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
    }

    @Test func failedDownloadSurfacesError() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        client.enqueue(json: #"{"status":"COMPLETED"}"#)
        client.enqueue(json: #"{"video":{"url":"https://cdn.example.com/clip.mp4"}}"#)
        client.enqueue(data: Data(), statusCode: 500)

        await #expect(throws: AgentGenerationError.downloadFailed(statusCode: 500)) {
            try await makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)
                .generateVideo(VideoGenerationRequest(prompt: "x"))
        }
    }

    @Test func cancellingSendsRemoteCancelAndRethrows() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(json: queuedRequestJSON)
        for _ in 0..<100 {
            client.enqueue(json: #"{"status":"IN_PROGRESS"}"#)
        }
        client.enqueue(json: #"{"status":"OK"}"#)
        let provider = makeProvider(downloadDirectory: makeDownloadDirectory(), client: client)

        let generationTask = Task {
            try await provider.generateVideo(VideoGenerationRequest(prompt: "x"))
        }
        for _ in 0..<200 where client.requests.count < 2 {
            try await Task.sleep(for: .milliseconds(5))
        }
        generationTask.cancel()

        await #expect(throws: CancellationError.self) {
            try await generationTask.value
        }
        let cancelRequest = client.requests.first { $0.httpMethod == "PUT" }
        #expect(cancelRequest?.url?.absoluteString == "https://agent.example.com/requests/r1/cancel")
    }
}

@Suite("Generation provider factory")
struct AgentGenerationProviderFactoryTests {
    private func makeFactory() -> AgentGenerationProviderFactory {
        AgentGenerationProviderFactory(
            httpClient: StubHTTPDataClient(),
            downloadDirectory: FileManager.default.temporaryDirectory,
            pollInterval: .milliseconds(1)
        )
    }

    @Test func missingEndpointBuildsEmptyRegistry() {
        let registry = makeFactory().makeRegistry(
            configuration: GenerationConfiguration(serviceName: "Agent", apiKey: "key")
        )

        for capability in GenerationCapability.allCases {
            #expect(!registry.hasProviders(for: capability))
        }
    }

    @Test func invalidEndpointBuildsEmptyRegistry() {
        let registry = makeFactory().makeRegistry(
            configuration: GenerationConfiguration(baseURL: "not a url", apiKey: "key")
        )

        #expect(!registry.hasProviders(for: .video))
    }

    @Test func configuredEndpointAdvertisesOnlyConfiguredCapabilities() throws {
        let registry = makeFactory().makeRegistry(
            configuration: GenerationConfiguration(
                serviceName: "Studio Agent",
                baseURL: "https://agent.example.com/generate",
                apiKey: "key",
                modelIDs: [.video: "video-model", .image: "image-model"]
            )
        )

        #expect(registry.hasProviders(for: .video))
        #expect(registry.hasProviders(for: .image))
        #expect(!registry.hasProviders(for: .music))
        #expect(!registry.hasProviders(for: .speech))
        #expect(registry.availableProviderNames(for: .video) == ["Studio Agent"])
        #expect(try registry.videoProvider().providerName == "Studio Agent")
    }

    @Test func configuredEndpointWithoutModelsAdvertisesEveryCapability() throws {
        let registry = makeFactory().makeRegistry(
            configuration: GenerationConfiguration(
                serviceName: "Studio Agent",
                baseURL: "https://agent.example.com/generate",
                apiKey: "key"
            )
        )

        for capability in GenerationCapability.allCases {
            #expect(registry.hasProviders(for: capability))
        }
    }

    @Test func unnamedAgentFallsBackToHost() {
        let registry = makeFactory().makeRegistry(
            configuration: GenerationConfiguration(baseURL: "https://agent.example.com/generate")
        )

        #expect(registry.availableProviderNames(for: .video) == ["agent.example.com"])
    }
}

@Suite("Generation response parsing")
struct GenerationResponseParserTests {
    @Test func findsVideoURL() throws {
        let data = Data(#"{"video":{"url":"https://cdn.example.com/a.mp4"}}"#.utf8)
        let url = try GenerationResponseParser.artifactURL(from: data, capability: .video)
        #expect(url.absoluteString == "https://cdn.example.com/a.mp4")
    }

    @Test func prefersCapabilityExtension() throws {
        let data = Data(
            #"{"thumbnail":{"url":"https://cdn.example.com/thumb.jpg"},"images":[{"url":"https://cdn.example.com/frame.png"}]}"#.utf8
        )
        let url = try GenerationResponseParser.artifactURL(from: data, capability: .image)
        #expect(url.lastPathComponent == "frame.png")
    }

    @Test func findsSpeechURL() throws {
        let data = Data(#"{"audio":{"url":"https://cdn.example.com/voice.mp3"}}"#.utf8)
        let url = try GenerationResponseParser.artifactURL(from: data, capability: .speech)
        #expect(url.lastPathComponent == "voice.mp3")
    }

    @Test func missingURLThrowsNoArtifact() {
        let data = Data(#"{"status":"ok"}"#.utf8)
        #expect(throws: AgentGenerationError.noArtifactURL) {
            try GenerationResponseParser.artifactURL(from: data, capability: .video)
        }
    }

    @Test func detailThrowsGenerationFailed() {
        let data = Data(#"{"detail":"Generation failed"}"#.utf8)
        #expect(throws: AgentGenerationError.generationFailed(detail: "Generation failed")) {
            try GenerationResponseParser.artifactURL(from: data, capability: .video)
        }
    }

    @Test func nonJSONThrowsInvalidResponse() {
        #expect(throws: AgentGenerationError.invalidResponse) {
            try GenerationResponseParser.artifactURL(from: Data("not json".utf8), capability: .video)
        }
    }

    @Test func fileExtensionKeepsKnownRemoteExtension() {
        #expect(GenerationResponseParser.fileExtension(for: .video, remoteURL: URL(fileURLWithPath: "/tmp/a.webm")) == "webm")
        #expect(GenerationResponseParser.fileExtension(for: .image, remoteURL: URL(fileURLWithPath: "/tmp/a.jpeg")) == "jpeg")
    }

    @Test func fileExtensionDefaultsForUnknownRemoteExtension() {
        #expect(GenerationResponseParser.fileExtension(for: .image, remoteURL: URL(fileURLWithPath: "/tmp/a")) == "png")
        #expect(GenerationResponseParser.fileExtension(for: .video, remoteURL: URL(fileURLWithPath: "/tmp/a.mp3")) == "mp4")
        #expect(GenerationResponseParser.fileExtension(for: .speech, remoteURL: URL(fileURLWithPath: "/tmp/a.bin")) == "mp3")
    }
}

@Suite("Generation configuration store")
struct LocalGenerationConfigurationStoreTests {
    private func makeStore() throws -> (store: LocalGenerationConfigurationStore, suiteName: String) {
        let suiteName = "com.editready.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditReady-secrets-\(suiteName)", isDirectory: true)
        let secretStore = FileSecretStore(account: "generation-api-key", directory: directory)
        return (LocalGenerationConfigurationStore(defaults: defaults, secretStore: secretStore), suiteName)
    }

    @Test func savesSecretAndSettingsInDefaults() throws {
        let (store, suiteName) = try makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        try store.saveAPIKey("  secret-key  ")
        try store.saveEndpoint("https://agent.example.com/generate")
        try store.saveServiceName("Studio Agent")
        try store.saveModelID("video-model", for: .video)

        let loaded = try store.load()
        #expect(loaded.apiKey == "secret-key")
        #expect(loaded.baseURL == "https://agent.example.com/generate")
        #expect(loaded.serviceName == "Studio Agent")
        #expect(loaded.modelID(for: .video) == "video-model")
        #expect(loaded.modelID(for: .image) == nil)

        try store.saveAPIKey(nil)
        #expect(try store.load().apiKey == nil)
    }

    @Test func emptyValuesRemoveStoredSettings() throws {
        let (store, suiteName) = try makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        try store.saveEndpoint("https://agent.example.com/generate")
        try store.saveModelID("video-model", for: .video)
        try store.saveEndpoint("   ")
        try store.saveModelID("   ", for: .video)

        let loaded = try store.load()
        #expect(loaded.baseURL == nil)
        #expect(loaded.modelID(for: .video) == nil)
    }
}
