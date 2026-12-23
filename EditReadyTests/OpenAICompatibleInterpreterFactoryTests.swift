import Foundation
import Testing
@testable import EditReady

@Suite("OpenAI-compatible interpreter factory")
struct OpenAICompatibleInterpreterFactoryTests {
    private func makeFactory() -> OpenAICompatibleInterpreterFactory {
        OpenAICompatibleInterpreterFactory(httpClient: StubHTTPDataClient())
    }

    @Test func unconfiguredModelProducesNoInterpreter() {
        #expect(makeFactory().makeInterpreter(configuration: AgentModelConfiguration()) == nil)
    }

    @Test func configuredModelProducesAnInterpreter() {
        let configuration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "smart-model",
            apiKey: "secret-key"
        )

        #expect(makeFactory().makeInterpreter(configuration: configuration) != nil)
    }
}
