import Foundation
import Testing
@testable import EditReady

@Suite("Agent generation error paths")
struct AgentGenerationErrorPathTests {
    private func makeProvider(
        downloadDirectory: URL = FileManager.default.temporaryDirectory,
        client: StubHTTPDataClient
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
            pollInterval: .milliseconds(1)
        )
    }

    @Test func everyErrorHasADistinctDescription() {
        let errors: [AgentGenerationError] = [
            .invalidEndpoint,
            .invalidResponse,
            .requestFailed(statusCode: 500, detail: nil),
            .requestFailed(statusCode: 500, detail: "boom"),
            .generationFailed(detail: nil),
            .generationFailed(detail: "boom"),
            .noArtifactURL,
            .downloadFailed(statusCode: 404),
            .generationTimedOut
        ]

        let descriptions = errors.compactMap(\.errorDescription)

        #expect(descriptions.count == errors.count)
        #expect(Set(descriptions).count == errors.count)
        #expect(
            AgentGenerationError.requestFailed(statusCode: 500, detail: nil).errorDescription
                == "Generation request failed with status 500."
        )
        #expect(
            AgentGenerationError.requestFailed(statusCode: 500, detail: "boom").errorDescription
                == "Generation request failed (500): boom"
        )
        #expect(AgentGenerationError.generationFailed(detail: nil).errorDescription == "Generation failed.")
        #expect(
            AgentGenerationError.downloadFailed(statusCode: 404).errorDescription
                == "Could not download the generated media (status 404)."
        )
    }

    @Test func queuedPayloadWithoutURLsIsTreatedAsAnImmediateResult() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"status":"COMPLETED","music":{"url":"https://cdn.example.com/track.m4a"}}"#)
        client.enqueue(data: Data("music-bytes".utf8))

        let artifact = try await makeProvider(downloadDirectory: directory, client: client)
            .generateMusic(MusicGenerationRequest(prompt: "Warm bed", duration: 12))

        #expect(artifact.capability == .music)
        #expect(artifact.fileURL.pathExtension == "m4a")
        #expect(client.requests.count == 2)
        let body = try #require(client.requests[0].httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["capability"] as? String == "music")
        #expect(payload["duration"] as? Double == 12)
    }

    @Test func imageRequestSendsDimensionsAndModel() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"images":[{"url":"https://cdn.example.com/frame.png"}]}"#)
        client.enqueue(data: Data("image-bytes".utf8), headers: ["Content-Type": "image/png"])

        _ = try await makeProvider(downloadDirectory: directory, client: client)
            .generateImage(ImageGenerationRequest(prompt: "A frame", width: 640, height: 480))

        let body = try #require(client.requests[0].httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["width"] as? Int == 640)
        #expect(payload["height"] as? Int == 480)
        #expect(payload["model"] as? String == "video-model")
        #expect(payload["prompt"] as? String == "A frame")
    }

    @Test func artifactPollingReportsFailedStatus() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"response_url":"https://agent.example.com/requests/r9"}"#)
        client.enqueue(json: #"{"status":"CANCELLED"}"#)

        await #expect(throws: AgentGenerationError.generationFailed(detail: "CANCELLED")) {
            try await makeProvider(client: client).generateImage(ImageGenerationRequest(prompt: "x"))
        }
    }

    @Test func artifactPollingReportsRequestFailure() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"response_url":"https://agent.example.com/requests/r9"}"#)
        client.enqueue(json: #"{"detail":"gone"}"#, statusCode: 410)

        await #expect(throws: AgentGenerationError.requestFailed(statusCode: 410, detail: "gone")) {
            try await makeProvider(client: client).generateImage(ImageGenerationRequest(prompt: "x"))
        }
    }

    @Test func artifactPollingThrowsWhenThePayloadHasNoArtifact() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"response_url":"https://agent.example.com/requests/r9"}"#)
        client.enqueue(json: #"{"message":"still working"}"#)

        await #expect(throws: AgentGenerationError.noArtifactURL) {
            try await makeProvider(client: client).generateImage(ImageGenerationRequest(prompt: "x"))
        }
    }

    @Test func cancellingWithoutACancelURLSendsNoRemoteCancel() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"status_url":"https://agent.example.com/requests/r1/status"}"#)
        for _ in 0..<100 {
            client.enqueue(json: #"{"status":"IN_PROGRESS"}"#)
        }
        let provider = makeProvider(client: client)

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
        #expect(!client.requests.contains { $0.httpMethod == "PUT" })
    }
}
