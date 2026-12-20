import Foundation

nonisolated struct AgentBridgeLocations: Sendable {
    let inbox: URL
    let outbox: URL
    let tokenFile: URL

    static func standard(applicationSupport: URL) -> AgentBridgeLocations {
        let bridgeDirectory = applicationSupport
            .appendingPathComponent("EditReady", isDirectory: true)
            .appendingPathComponent("Agent Bridge", isDirectory: true)
        return AgentBridgeLocations(
            inbox: bridgeDirectory.appendingPathComponent("inbox", isDirectory: true),
            outbox: bridgeDirectory.appendingPathComponent("outbox", isDirectory: true),
            tokenFile: bridgeDirectory.appendingPathComponent("token")
        )
    }
}

nonisolated struct AgentBridgeResponse: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable {
        case executed
        case rejected
        case failed
    }

    struct SkippedCommand: Codable, Equatable, Sendable {
        let type: String
        let reason: String
    }

    let requestID: String
    let status: Status
    let message: String
    let executedCommands: [String]
    let skippedCommands: [SkippedCommand]
}

@MainActor
final class AgentBridge {
    static let destructiveCommands: Set<String> = [
        "removeFillerWords",
        "deleteSelectedClip",
        "trimSelectedLeading",
        "trimSelectedTrailing"
    ]

    private let locations: AgentBridgeLocations
    private let actions: any AgentEditorActions
    private let fileManager: FileManager
    private(set) var token = ""

    init(
        locations: AgentBridgeLocations,
        actions: any AgentEditorActions,
        fileManager: FileManager = .default
    ) {
        self.locations = locations
        self.actions = actions
        self.fileManager = fileManager
    }

    func prepare() throws {
        try fileManager.createDirectory(at: locations.inbox, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: locations.outbox, withIntermediateDirectories: true)
        token = try loadOrCreateToken()
    }

    func run() async {
        do {
            try prepare()
        } catch {
            return
        }
        while !Task.isCancelled {
            await processInbox()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    @discardableResult
    func processInbox() async -> [AgentBridgeResponse] {
        let requestURLs = ((try? fileManager.contentsOfDirectory(
            at: locations.inbox,
            includingPropertiesForKeys: nil
        )) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var responses: [AgentBridgeResponse] = []
        for requestURL in requestURLs {
            responses.append(await handle(requestURL: requestURL))
        }
        return responses
    }

    private func handle(requestURL: URL) async -> AgentBridgeResponse {
        let requestID = requestURL.deletingPathExtension().lastPathComponent
        let response: AgentBridgeResponse
        do {
            let contents = try String(contentsOf: requestURL, encoding: .utf8)
            response = try await handleRequest(id: requestID, contents: contents)
        } catch let error as InvalidAgentPlanError {
            response = AgentBridgeResponse(
                requestID: requestID,
                status: .rejected,
                message: error.localizedDescription,
                executedCommands: [],
                skippedCommands: []
            )
        } catch {
            response = AgentBridgeResponse(
                requestID: requestID,
                status: .failed,
                message: "The bridge request could not be read: \(error.localizedDescription)",
                executedCommands: [],
                skippedCommands: []
            )
        }
        if write(response) {
            try? fileManager.removeItem(at: requestURL)
        }
        return response
    }

    private func handleRequest(id requestID: String, contents: String) async throws -> AgentBridgeResponse {
        guard let data = contents.data(using: .utf8),
              let envelope = try? JSONDecoder().decode(AgentBridgeEnvelope.self, from: data) else {
            throw AgentBridgeError.malformedRequest
        }
        guard matchesToken(envelope.token ?? "") else {
            return AgentBridgeResponse(
                requestID: requestID,
                status: .rejected,
                message: "Invalid bridge token.",
                executedCommands: [],
                skippedCommands: []
            )
        }
        let plan = try ParseModelAgentPlanUseCase().execute(contents)
        let destructiveTypes = plan.commands
            .map(Self.typeName(of:))
            .filter { Self.destructiveCommands.contains($0) }
        guard destructiveTypes.isEmpty || envelope.confirmed == true else {
            return AgentBridgeResponse(
                requestID: requestID,
                status: .rejected,
                message: "This request changes or deletes content (\(destructiveTypes.joined(separator: ", "))). Resend with \"confirmed\": true.",
                executedCommands: [],
                skippedCommands: []
            )
        }
        var executedCommands: [String] = []
        var skippedCommands: [AgentBridgeResponse.SkippedCommand] = []
        for command in plan.commands {
            let type = Self.typeName(of: command)
            switch await AgentCommandRunner.run(command, on: actions) {
            case .performed:
                executedCommands.append(type)
            case .skipped(let reason):
                skippedCommands.append(.init(type: type, reason: reason))
            }
        }
        let status: AgentBridgeResponse.Status
        let message: String
        if executedCommands.isEmpty, !skippedCommands.isEmpty {
            status = .rejected
            message = "No commands could run. " + Self.describe(skippedCommands)
        } else {
            status = .executed
            message = plan.summary
                + (skippedCommands.isEmpty ? "" : " " + Self.describe(skippedCommands))
        }
        return AgentBridgeResponse(
            requestID: requestID,
            status: status,
            message: message,
            executedCommands: executedCommands,
            skippedCommands: skippedCommands
        )
    }

    @discardableResult
    private func write(_ response: AgentBridgeResponse) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(response) else { return false }
        let destination = locations.outbox.appendingPathComponent("\(response.requestID).json")
        do {
            try data.write(to: destination, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private func loadOrCreateToken() throws -> String {
        if let existing = try? String(contentsOf: locations.tokenFile, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !existing.isEmpty {
            return existing
        }
        let newToken = UUID().uuidString
        try newToken.write(to: locations.tokenFile, atomically: true, encoding: .utf8)
        try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: locations.tokenFile.path)
        return newToken
    }

    private func matchesToken(_ candidate: String) -> Bool {
        let expected = Array(token.utf8)
        let given = Array(candidate.utf8)
        guard !expected.isEmpty, expected.count == given.count else { return false }
        var difference: UInt8 = 0
        for (lhs, rhs) in zip(expected, given) {
            difference |= lhs ^ rhs
        }
        return difference == 0
    }

    private static func describe(_ skipped: [AgentBridgeResponse.SkippedCommand]) -> String {
        "Skipped: " + skipped.map { "\($0.type) (\($0.reason))" }.joined(separator: ", ")
    }

    private static func typeName(of command: AgentCommand) -> String {
        switch command {
        case .removeFillerWords: return "removeFillerWords"
        case .splitAtPlayhead: return "splitAtPlayhead"
        case .deleteSelectedClip: return "deleteSelectedClip"
        case .moveSelectedClipLeft: return "moveSelectedClipLeft"
        case .moveSelectedClipRight: return "moveSelectedClipRight"
        case .trimSelectedLeading: return "trimSelectedLeading"
        case .trimSelectedTrailing: return "trimSelectedTrailing"
        case .undo: return "undo"
        case .redo: return "redo"
        case .showCaptions: return "showCaptions"
        case .hideCaptions: return "hideCaptions"
        case .transcribeSelectedAsset: return "transcribeSelectedAsset"
        }
    }
}

nonisolated enum AgentBridgeError: LocalizedError, Equatable {
    case malformedRequest

    var errorDescription: String? {
        "The bridge request must be JSON with a token and a commands array."
    }
}

private nonisolated struct AgentBridgeEnvelope: Decodable {
    let token: String?
    let confirmed: Bool?
}
