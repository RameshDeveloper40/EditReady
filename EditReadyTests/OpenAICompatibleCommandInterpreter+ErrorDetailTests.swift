import Foundation
import Testing
@testable import EditReady

@Suite("OpenAI-compatible interpreter error details")
struct OpenAICompatibleInterpreterErrorDetailTests {
    private func makeInterpreter(client: StubHTTPDataClient) -> OpenAICompatibleCommandInterpreter {
        OpenAICompatibleCommandInterpreter(
            configuration: AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1/chat/completions",
                modelName: "smart-model",
                apiKey: "secret-key"
            ),
            httpClient: client
        )
    }

    @Test func detailFallsBackToTheDetailKey() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"detail":"Rate limited"}"#, statusCode: 429)

        await #expect(throws: AgentInterpretationError.requestFailed(statusCode: 429, detail: "Rate limited")) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func detailFallsBackToTheMessageKey() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"message":"Server on fire"}"#, statusCode: 500)

        await #expect(throws: AgentInterpretationError.requestFailed(statusCode: 500, detail: "Server on fire")) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func nonJSONErrorBodyHasNoDetail() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: "oops", statusCode: 503)

        await #expect(throws: AgentInterpretationError.requestFailed(statusCode: 503, detail: nil)) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func emptyContentThrowsEmptyResponse() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[{"message":{"content":""}}]}"#)

        await #expect(throws: AgentInterpretationError.emptyResponse) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func errorDescriptionsCoverEveryCase() {
        #expect(
            AgentInterpretationError.notConfigured.errorDescription
                == "Set your model endpoint and model name in agent settings. Remote endpoints also need an API key."
        )
        #expect(
            AgentInterpretationError.requestFailed(statusCode: 400, detail: nil).errorDescription
                == "The model request failed with status 400."
        )
        #expect(
            AgentInterpretationError.requestFailed(statusCode: 400, detail: "Bad request").errorDescription
                == "The model request failed (400): Bad request"
        )
        #expect(AgentInterpretationError.emptyResponse.errorDescription == "The model returned an empty reply.")
    }
}
