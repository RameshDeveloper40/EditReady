import Foundation
import Observation

@MainActor
@Observable
final class MCPService {
    enum Status: Equatable {
        case stopped
        case running(port: UInt16)
        case failed(String)

        var title: String {
            switch self {
            case .stopped: return "Stopped"
            case .running(let port): return "Running on 127.0.0.1:\(port)"
            case .failed(let message): return "Failed: \(message)"
            }
        }
    }

    private(set) var configuration: MCPConfiguration
    private(set) var token: String
    private(set) var status: Status = .stopped

    private let store: any MCPConfigurationStore
    private let editor: any AgentEditorActions
    private let server = MCPHTTPServer()

    init(editor: any AgentEditorActions, store: any MCPConfigurationStore) {
        self.editor = editor
        self.store = store
        configuration = (try? store.loadConfiguration()) ?? .default
        let storedToken = (try? store.loadToken()) ?? nil
        if let storedToken, !storedToken.isEmpty {
            token = storedToken
        } else {
            token = Self.makeToken()
            try? store.saveToken(token)
        }
    }

    var endpointURL: String {
        "http://127.0.0.1:\(configuration.port)/mcp"
    }

    var claudeCodeCommand: String {
        "claude mcp add --transport http editready \(endpointURL) --header \"Authorization: Bearer \(token)\""
    }

    var jsonConfiguration: String {
        """
        {
          "mcpServers": {
            "editready": {
              "type": "http",
              "url": "\(endpointURL)",
              "headers": {
                "Authorization": "Bearer \(token)"
              }
            }
          }
        }
        """
    }

    func startIfEnabled() {
        guard configuration.isEnabled, !server.isRunning else { return }
        start()
    }

    func setEnabled(_ isEnabled: Bool) {
        configuration.isEnabled = isEnabled
        persist()
        if isEnabled {
            start()
        } else {
            stop()
        }
    }

    func setPort(_ port: UInt16) {
        guard port != configuration.port else { return }
        configuration.port = port
        persist()
        if configuration.isEnabled {
            restart()
        }
    }

    func regenerateToken() {
        token = Self.makeToken()
        do {
            try store.saveToken(token)
        } catch {
            status = .failed(error.localizedDescription)
            return
        }
        if configuration.isEnabled {
            restart()
        }
    }

    func start() {
        let router = MCPToolRouter(editor: editor, token: token)
        do {
            let port = try server.start(port: configuration.port) { request in
                await router.httpReply(for: request)
            }
            status = .running(port: port)
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    func stop() {
        server.stop()
        status = .stopped
    }

    func restart() {
        stop()
        start()
    }

    private func persist() {
        do {
            try store.saveConfiguration(configuration)
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    private static func makeToken() -> String {
        let first = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let second = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        return first + second
    }
}
