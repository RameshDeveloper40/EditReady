import Foundation

@MainActor
final class PluginRegistry {
    typealias Handler = @MainActor (EditorViewModel) async -> AgentActionOutcome

    private var handlers: [String: Handler] = [:]

    var registeredCommandNames: [String] {
        handlers.keys.sorted()
    }

    func register(commandName: String, handler: @escaping Handler) {
        let trimmedName = commandName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        handlers[trimmedName] = handler
    }

    func unregister(commandName: String) {
        handlers.removeValue(forKey: commandName)
    }

    func execute(commandName: String, on editorViewModel: EditorViewModel) async -> AgentActionOutcome {
        guard let handler = handlers[commandName] else {
            return .skipped("No plugin command named \"\(commandName)\". Register it first.")
        }
        return await handler(editorViewModel)
    }
}
