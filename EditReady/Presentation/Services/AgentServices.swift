import Foundation
import OSLog

nonisolated protocol AgentCommandInterpreting: Sendable {
    func interpret(prompt: String) async throws -> AgentPlan
}

nonisolated protocol AgentCommandInterpreterFactory {
    func makeInterpreter(configuration: AgentModelConfiguration) -> (any AgentCommandInterpreting)?
}
