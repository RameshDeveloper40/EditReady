import Foundation

nonisolated struct OpenAICompatibleInterpreterFactory: AgentCommandInterpreterFactory {
    private let httpClient: any HTTPDataClient

    init(httpClient: any HTTPDataClient) {
        self.httpClient = httpClient
    }

    func makeInterpreter(configuration: AgentModelConfiguration) -> (any AgentCommandInterpreting)? {
        guard configuration.isConfigured else { return nil }
        return OpenAICompatibleCommandInterpreter(configuration: configuration, httpClient: httpClient)
    }
}
