import Foundation
import Testing
@testable import EditReady

private let liveAgentConfigurationURL = URL(filePath: "/tmp/editready-agent-live.json")

private struct LiveAgentConfiguration: Decodable {
    let endpointURL: String
    let modelName: String
    let apiKey: String?
}

@Suite(
    "Live agent model",
    .enabled(if: FileManager.default.fileExists(atPath: liveAgentConfigurationURL.path))
)
struct AgentLiveModelTests {
    private func makeLiveInterpreter() throws -> OpenAICompatibleCommandInterpreter {
        let configuration = try JSONDecoder().decode(
            LiveAgentConfiguration.self,
            from: Data(contentsOf: liveAgentConfigurationURL)
        )
        return OpenAICompatibleCommandInterpreter(
            configuration: AgentModelConfiguration(
                endpointURL: configuration.endpointURL,
                modelName: configuration.modelName,
                apiKey: configuration.apiKey,
                temperature: 0
            ),
            httpClient: URLSessionHTTPDataClient()
        )
    }

    @Test func turnsEditingPromptIntoExecutablePlan() async throws {
        let plan = try await makeLiveInterpreter()
            .interpret(prompt: "Trim 2 seconds from the start of the selected clip")

        #expect(plan.commands == [.trimSelectedLeading(seconds: 2)])
    }

    @Test func turnsInspectionPromptIntoInspectionCommand() async throws {
        let plan = try await makeLiveInterpreter()
            .interpret(prompt: "What is on the timeline right now?")

        #expect(plan.commands.contains(.inspectTimeline))
    }
}
