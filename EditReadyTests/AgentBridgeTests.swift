import Foundation
import Testing
@testable import EditReady

@MainActor
private final class BridgeEditorActions: AgentEditorActions {
    var executedCommands: [String] = []
    var skippedCommandNames: Set<String> = []

    private func record(_ name: String) -> AgentActionOutcome {
        guard !skippedCommandNames.contains(name) else {
            return .skipped("Not available right now.")
        }
        executedCommands.append(name)
        return .performed
    }

    func removeFillerWordsFromTranscript() async -> AgentActionOutcome { record("fillers") }
    func splitAtPlayhead() async -> AgentActionOutcome { record("split") }
    func deleteSelectedClip() async -> AgentActionOutcome { record("delete") }

    func moveSelectedClip(offset: Int) async -> AgentActionOutcome {
        record(offset < 0 ? "moveLeft" : "moveRight")
    }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        record("trim-\(edge)-\(seconds)")
    }

    func undo() async -> AgentActionOutcome { record("undo") }
    func redo() async -> AgentActionOutcome { record("redo") }

    func setCaptionsVisible(_ visible: Bool) -> AgentActionOutcome {
        record(visible ? "captionsOn" : "captionsOff")
    }

    func transcribeSelectedAsset() async -> AgentActionOutcome { record("transcribe") }
}

@Suite("Agent bridge")
@MainActor
struct AgentBridgeTests {
    private struct BridgeHarness {
        let bridge: AgentBridge
        let actions: BridgeEditorActions
        let locations: AgentBridgeLocations
        let directory: URL
    }

    private func makeHarness() throws -> BridgeHarness {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let locations = AgentBridgeLocations(
            inbox: directory.appendingPathComponent("inbox"),
            outbox: directory.appendingPathComponent("outbox"),
            tokenFile: directory.appendingPathComponent("token")
        )
        let actions = BridgeEditorActions()
        let bridge = AgentBridge(locations: locations, actions: actions)
        try bridge.prepare()
        return BridgeHarness(bridge: bridge, actions: actions, locations: locations, directory: directory)
    }

    private func writeRequest(_ contents: String, id: String, harness: BridgeHarness) throws {
        try contents.write(
            to: harness.locations.inbox.appendingPathComponent("\(id).json"),
            atomically: true,
            encoding: .utf8
        )
    }

    private func readResponse(id: String, harness: BridgeHarness) throws -> AgentBridgeResponse {
        let data = try Data(contentsOf: harness.locations.outbox.appendingPathComponent("\(id).json"))
        return try JSONDecoder().decode(AgentBridgeResponse.self, from: data)
    }

    @Test func executesValidRequestAndWritesResponse() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","commands":[{"type":"splitAtPlayhead"},{"type":"showCaptions"}]}"#,
            id: "request-1",
            harness: harness
        )

        let responses = await harness.bridge.processInbox()

        #expect(harness.actions.executedCommands == ["split", "captionsOn"])
        #expect(responses.count == 1)
        #expect(responses[0].status == .executed)
        let response = try readResponse(id: "request-1", harness: harness)
        #expect(response.executedCommands == ["splitAtPlayhead", "showCaptions"])
        #expect(
            !FileManager.default.fileExists(
                atPath: harness.locations.inbox.appendingPathComponent("request-1.json").path
            )
        )
    }

    @Test func rejectsWrongToken() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        try writeRequest(#"{"token":"wrong","commands":[{"type":"undo"}]}"#, id: "request-2", harness: harness)

        await harness.bridge.processInbox()

        #expect(harness.actions.executedCommands.isEmpty)
        #expect(try readResponse(id: "request-2", harness: harness).status == .rejected)
    }

    @Test func destructiveRequestRequiresConfirmation() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","commands":[{"type":"deleteSelectedClip"}]}"#,
            id: "request-3",
            harness: harness
        )

        await harness.bridge.processInbox()

        #expect(harness.actions.executedCommands.isEmpty)
        let rejected = try readResponse(id: "request-3", harness: harness)
        #expect(rejected.status == .rejected)
        #expect(rejected.message.contains("confirmed"))

        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","confirmed":true,"commands":[{"type":"deleteSelectedClip"}]}"#,
            id: "request-4",
            harness: harness
        )
        await harness.bridge.processInbox()
        #expect(harness.actions.executedCommands == ["delete"])
    }

    @Test func invalidCommandIsRejected() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","commands":[{"type":"explode"}]}"#,
            id: "request-5",
            harness: harness
        )

        await harness.bridge.processInbox()

        let response = try readResponse(id: "request-5", harness: harness)
        #expect(response.status == .rejected)
        #expect(response.message.contains("unknown edit"))
    }

    @Test func malformedRequestGetsFailedResponse() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        try writeRequest("not json", id: "request-6", harness: harness)

        await harness.bridge.processInbox()

        #expect(try readResponse(id: "request-6", harness: harness).status == .failed)
    }

    @Test func skippedCommandsAreNotReportedAsExecuted() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        harness.actions.skippedCommandNames = ["moveLeft"]
        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","commands":[{"type":"splitAtPlayhead"},{"type":"moveSelectedClipLeft"}]}"#,
            id: "request-7",
            harness: harness
        )

        await harness.bridge.processInbox()

        let response = try readResponse(id: "request-7", harness: harness)
        #expect(response.status == .executed)
        #expect(response.executedCommands == ["splitAtPlayhead"])
        #expect(
            response.skippedCommands
                == [AgentBridgeResponse.SkippedCommand(type: "moveSelectedClipLeft", reason: "Not available right now.")]
        )
        #expect(response.message.contains("moveSelectedClipLeft (Not available right now.)"))
    }

    @Test func allSkippedCommandsAreRejectedWithReasons() async throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        harness.actions.skippedCommandNames = ["moveLeft"]
        try writeRequest(
            #"{"token":"\#(harness.bridge.token)","commands":[{"type":"moveSelectedClipLeft"}]}"#,
            id: "request-8",
            harness: harness
        )

        await harness.bridge.processInbox()

        let response = try readResponse(id: "request-8", harness: harness)
        #expect(response.status == .rejected)
        #expect(response.executedCommands.isEmpty)
        #expect(response.message.contains("Not available right now."))
    }

    @Test func standardLocationsLiveUnderEditReadyFolder() {
        let locations = AgentBridgeLocations.standard(
            applicationSupport: URL(fileURLWithPath: "/tmp/support")
        )

        #expect(locations.inbox.path == "/tmp/support/EditReady/Agent Bridge/inbox")
        #expect(locations.outbox.path == "/tmp/support/EditReady/Agent Bridge/outbox")
        #expect(locations.tokenFile.path == "/tmp/support/EditReady/Agent Bridge/token")
    }

    @Test func tokenPersistsAcrossInstances() throws {
        let harness = try makeHarness()
        defer { try? FileManager.default.removeItem(at: harness.directory) }
        let second = AgentBridge(locations: harness.locations, actions: BridgeEditorActions())

        try second.prepare()

        #expect(second.token == harness.bridge.token)
    }
}
