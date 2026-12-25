import Foundation
import Testing
@testable import EditReady

private struct StubAgentSettingsFailure: LocalizedError {
    var errorDescription: String? { "Could not save" }
}

@MainActor
private final class StubAgentEditorActions: AgentEditorActions {
    var executedCommands: [String] = []
    var skippedReasons: [String: String] = [:]

    private func record(_ name: String) -> AgentActionOutcome {
        executedCommands.append(name)
        if let reason = skippedReasons[name] { return .skipped(reason) }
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
    func seekPlayhead(seconds: Double) -> AgentActionOutcome { record("seek-\(seconds)") }
    func splitAt(seconds: Double) async -> AgentActionOutcome { record("splitAt-\(seconds)") }
    func addTitle(text: String) async -> AgentActionOutcome { record("title-\(text)") }
    func selectClip(at index: Int) -> AgentActionOutcome { record("select-\(index)") }
    func addClip(named name: String) async -> AgentActionOutcome { record("clip-\(name)") }
    func addAudio(named name: String) async -> AgentActionOutcome { record("audio-\(name)") }
    func setTitleText(text: String) async -> AgentActionOutcome { record("titleText-\(text)") }
    func setTitleColor(named color: TitleColor) async -> AgentActionOutcome { record("titleColor-\(color.rawValue)") }
    func setTitleStyle(style: MotionGraphicsStyle) async -> AgentActionOutcome { record("titleStyle-\(style.rawValue)") }
    func setClipExposure(value: Double) async -> AgentActionOutcome { record("exposure-\(value)") }
    func setClipContrast(value: Double) async -> AgentActionOutcome { record("contrast-\(value)") }
    func setClipSaturation(value: Double) async -> AgentActionOutcome { record("saturation-\(value)") }
    func setClipTemperature(value: Double) async -> AgentActionOutcome { record("temperature-\(value)") }
    func resetClipColor() async -> AgentActionOutcome { record("resetColor") }
    func applyColorCorrectionPreset(_ preset: ColorCorrectionPreset) async -> AgentActionOutcome { record("applyColorCorrectionPreset") }
    func addMarkerAtPlayhead(name: String) async -> AgentActionOutcome { record("addMarker") }
    func deleteMarker(at index: Int) async -> AgentActionOutcome { record("deleteMarker") }
    func setClipSpeed(value: Double) async -> AgentActionOutcome { record("speed-\(value)") }
    func setClipFreezeFrame(frozen: Bool) async -> AgentActionOutcome { record("freeze-\(frozen)") }
    func markIn() async -> AgentActionOutcome { record("markIn") }
    func markOut() async -> AgentActionOutcome { record("markOut") }
    func clearRange() async -> AgentActionOutcome { record("clearRange") }
    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome { record("selectAudio-\(track)-\(index)") }
    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome { record("moveAudio-\(seconds)") }
    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome { record("trimAudio-\(edge)-\(seconds)") }
    func createAudioTrack() async -> AgentActionOutcome { record("createAudioTrack") }
    func deleteAudioTrack(index: Int) async -> AgentActionOutcome { record("deleteAudioTrack-\(index)") }
    func detectScenes() async -> AgentActionOutcome { record("detectScenes") }
    func matchColorToClip(index: Int) async -> AgentActionOutcome { record("matchColor-\(index)") }
    func cleanUpSpeech(kind: SpeechCleanupKind?, pacing: SpeechPacing) async -> AgentActionOutcome { record("cleanup-\(kind?.rawValue ?? "all")-\(pacing.rawValue)") }
    func selectMedia(at index: Int) -> AgentActionOutcome { record("selectMedia-\(index)") }
    func removeMedia(named name: String) async -> AgentActionOutcome { record("removeMedia-\(name)") }
    func deleteWordMatching(text: String) async -> AgentActionOutcome { record("deleteWord-\(text)") }

    func timelineDescription() -> String { "Timeline: stub." }
    func mediaDescription() -> String { "Media pool: stub." }
    func transcriptDescription() -> String { "Transcript: stub." }

    var previewPlans: [AgentPlan?] = []
    func setPendingEditPreview(plan: AgentPlan?) {
        previewPlans.append(plan)
    }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        switch command {
        case .removeFillerWords: return await removeFillerWordsFromTranscript()
        case .splitAtPlayhead: return await splitAtPlayhead()
        case .deleteSelectedClip: return await deleteSelectedClip()
        case .moveSelectedClipLeft: return await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight: return await moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds): return await trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds): return await trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo: return await undo()
        case .redo: return await redo()
        case .showCaptions: return setCaptionsVisible(true)
        case .hideCaptions: return setCaptionsVisible(false)
        case .transcribeSelectedAsset: return await transcribeSelectedAsset()
        case .inspectTimeline: return .answered(timelineDescription())
        case .inspectMedia: return .answered(mediaDescription())
        case .inspectTranscript: return .answered(transcriptDescription())
        case .seekPlayhead(let seconds): return seekPlayhead(seconds: seconds)
        case .splitAtTime(let seconds): return await splitAt(seconds: seconds)
        case .addTitle(let text): return await addTitle(text: text)
        case .selectClip(let index): return selectClip(at: index)
        case .addClip(let name): return await addClip(named: name)
        case .addAudio(let name): return await addAudio(named: name)
        case .setTitleText(let text): return await setTitleText(text: text)
        case .setTitleColor(let color): return await setTitleColor(named: color)
        case .setTitleStyle(let style): return await setTitleStyle(style: style)
        case .setClipExposure(let value): return await setClipExposure(value: value)
        case .setClipContrast(let value): return await setClipContrast(value: value)
        case .setClipSaturation(let value): return await setClipSaturation(value: value)
        case .setClipTemperature(let value): return await setClipTemperature(value: value)
        case .resetClipColor: return await resetClipColor()
        case .applyColorCorrectionPreset(let preset): return await applyColorCorrectionPreset(preset)
        case .addMarker(let name): return await addMarkerAtPlayhead(name: name)
        case .deleteMarker(let index): return await deleteMarker(at: index)
        case .setClipSpeed(let value): return await setClipSpeed(value: value)
        case .setClipFreezeFrame(let frozen): return await setClipFreezeFrame(frozen: frozen)
        case .markIn: return await markIn()
        case .markOut: return await markOut()
        case .clearRange: return await clearRange()
        case .selectAudioClip(let track, let index): return selectAudioClip(track: track, index: index)
        case .moveSelectedAudioClip(let seconds): return await moveSelectedAudioClip(seconds: seconds)
        case .trimSelectedAudioClip(let edge, let seconds): return await trimSelectedAudioClip(edge: edge, seconds: seconds)
        case .createAudioTrack: return await createAudioTrack()
        case .deleteAudioTrack(let index): return await deleteAudioTrack(index: index)
        case .detectScenes: return await detectScenes()
        case .matchColorToClip(let index): return await matchColorToClip(index: index)
        case .cleanUpSpeech(let kind, let pacing): return await cleanUpSpeech(kind: kind, pacing: pacing)
        case .selectMedia(let index): return selectMedia(at: index)
        case .removeMedia(let name): return await removeMedia(named: name)
        case .deleteWord(let text): return await deleteWordMatching(text: text)
        }
    }
}

final class StubAgentMemoryStore: AgentMemoryStore {
    var memory = AgentMemory()
    var savedMemories: [AgentMemory] = []
    var loadError: Error?
    var saveError: Error?

    func load() throws -> AgentMemory {
        if let loadError { throw loadError }
        return memory
    }

    func save(_ memory: AgentMemory) throws {
        if let saveError { throw saveError }
        savedMemories.append(memory)
        self.memory = memory
    }
}

final class StubAgentModelConfigurationStore: AgentModelConfigurationStore {
    var configuration = AgentModelConfiguration.empty
    var savedConfigurations: [AgentModelConfiguration] = []
    var saveError: Error?

    func load() throws -> AgentModelConfiguration {
        configuration
    }

    func save(_ configuration: AgentModelConfiguration) throws {
        if let saveError { throw saveError }
        savedConfigurations.append(configuration)
        self.configuration = configuration
    }
}

final class FailingAgentConversationStore: AgentConversationStore {
    var conversations: [AgentConversation] = []
    var loadError: Error?
    var saveError: Error?

    func load() throws -> [AgentConversation] {
        if let loadError { throw loadError }
        return conversations
    }

    func save(_ conversations: [AgentConversation]) throws {
        if let saveError { throw saveError }
        self.conversations = conversations
    }
}

enum StubAgentInterpreterOutcome: Sendable {
    case plan(AgentPlan)
    case invalidPlan
    case requestFailure
}

struct StubAgentInterpreter: AgentCommandInterpreting {
    let outcome: StubAgentInterpreterOutcome

    func interpret(prompt: String) async throws -> AgentPlan {
        switch outcome {
        case .plan(let plan):
            return plan
        case .invalidPlan:
            throw InvalidAgentPlanError.unknownCommand("explode")
        case .requestFailure:
            throw AgentInterpretationError.requestFailed(statusCode: 500, detail: nil)
        }
    }
}

final class StubAgentInterpreterFactory: AgentCommandInterpreterFactory {
    var interpreter: (any AgentCommandInterpreting)?
    var receivedConfigurations: [AgentModelConfiguration] = []

    func makeInterpreter(configuration: AgentModelConfiguration) -> (any AgentCommandInterpreting)? {
        receivedConfigurations.append(configuration)
        return interpreter
    }
}

actor SequenceAgentInterpreter: AgentCommandInterpreting {
    private var outcomes: [StubAgentInterpreterOutcome]
    private(set) var receivedPrompts: [String] = []

    init(outcomes: [StubAgentInterpreterOutcome]) {
        self.outcomes = outcomes
    }

    func interpret(prompt: String) async throws -> AgentPlan {
        receivedPrompts.append(prompt)
        guard !outcomes.isEmpty else {
            throw UnsupportedAgentRequest()
        }
        switch outcomes.removeFirst() {
        case .plan(let plan):
            return plan
        case .invalidPlan:
            throw InvalidAgentPlanError.unknownCommand("explode")
        case .requestFailure:
            throw AgentInterpretationError.requestFailed(statusCode: 500, detail: nil)
        }
    }
}

@Suite("Model agent plan parsing")
struct ModelAgentPlanParserTests {
    private let parser = ParseModelAgentPlanUseCase()

    @Test func parsesCommandsAndBuildsSummary() throws {
        let plan = try parser.execute(#"{"commands":[{"type":"undo"},{"type":"showCaptions"}]}"#)
        #expect(plan.commands == [.undo, .showCaptions])
        #expect(plan.summary == AgentCommandSummary.make(for: [.undo, .showCaptions]))
    }

    @Test func ignoresModelProvidedSummary() throws {
        let plan = try parser.execute(
            #"{"summary":"Everything is fine","commands":[{"type":"deleteSelectedClip"}]}"#
        )
        #expect(plan.summary == "Deleted the selected clip.")
    }

    @Test func extractsJSONFromCodeFence() throws {
        let plan = try parser.execute("```json\n{\"commands\":[{\"type\":\"redo\"}]}\n```")
        #expect(plan.commands == [.redo])
    }

    @Test func rejectsUnknownCommand() {
        #expect(throws: InvalidAgentPlanError.unknownCommand("explode")) {
            try parser.execute(#"{"commands":[{"type":"explode"}]}"#)
        }
    }

    @Test func rejectsMissingType() {
        #expect(throws: InvalidAgentPlanError.missingCommandType) {
            try parser.execute(#"{"commands":[{"seconds":1}]}"#)
        }
    }

    @Test func rejectsEmptyPlan() {
        #expect(throws: InvalidAgentPlanError.emptyPlan) {
            try parser.execute(#"{"commands":[]}"#)
        }
    }

    @Test func rejectsInvalidTrimSeconds() {
        #expect(throws: InvalidAgentPlanError.missingTrimSeconds) {
            try parser.execute(#"{"commands":[{"type":"trimSelectedLeading"}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.unsafeTrimSeconds(99)) {
            try parser.execute(#"{"commands":[{"type":"trimSelectedTrailing","seconds":99}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.unsafeTrimSeconds(0)) {
            try parser.execute(#"{"commands":[{"type":"trimSelectedTrailing","seconds":0}]}"#)
        }
    }

    @Test func parsesReplyWithoutCommands() throws {
        let plan = try parser.execute(#"{"commands":[],"reply":"Hi! Tell me what to edit."}"#)

        #expect(plan.commands.isEmpty)
        #expect(plan.reply == "Hi! Tell me what to edit.")
    }

    @Test func parsesPlayheadCommands() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"seekPlayhead","seconds":5},{"type":"splitAtTime","seconds":12.5}]}"#
        )

        #expect(plan.commands == [.seekPlayhead(seconds: 5), .splitAtTime(seconds: 12.5)])
    }

    @Test func parsesTitleAndClipSelection() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"addTitle","text":"Ramesh gadagoju"},{"type":"selectClip","index":2}]}"#
        )

        #expect(plan.commands == [.addTitle(text: "Ramesh gadagoju"), .selectClip(index: 2)])
    }

    @Test func parsesMediaAdditions() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"addClip","name":"Beach"},{"type":"addAudio","name":"Music"}]}"#
        )

        #expect(plan.commands == [.addClip(named: "Beach"), .addAudio(named: "Music")])
    }

    @Test func rejectsMediaAdditionWithoutName() {
        #expect(throws: InvalidAgentPlanError.missingMediaName) {
            try parser.execute(#"{"commands":[{"type":"addClip","name":"  "}]}"#)
        }
    }

    @Test func parsesTitleEdits() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"setTitleText","text":"New"},{"type":"setTitleColor","color":"Red"},{"type":"setTitleStyle","style":"lowerThird"}]}"#
        )

        #expect(plan.commands == [
            .setTitleText(text: "New"),
            .setTitleColor(color: .red),
            .setTitleStyle(style: .lowerThird)
        ])
    }

    @Test func rejectsUnknownTitleEdits() {
        #expect(throws: InvalidAgentPlanError.unknownTitleColor("teal")) {
            try parser.execute(#"{"commands":[{"type":"setTitleColor","color":"teal"}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.unknownTitleStyle("cinematic")) {
            try parser.execute(#"{"commands":[{"type":"setTitleStyle","style":"cinematic"}]}"#)
        }
    }

    @Test func parsesColorAndRangeCommands() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"setClipExposure","value":0.5},{"type":"setClipContrast","value":1.2},{"type":"setClipSaturation","value":0.8},{"type":"setClipTemperature","value":25},{"type":"resetClipColor"},{"type":"markIn"},{"type":"markOut"},{"type":"clearRange"}]}"#
        )

        #expect(plan.commands == [
            .setClipExposure(value: 0.5),
            .setClipContrast(value: 1.2),
            .setClipSaturation(value: 0.8),
            .setClipTemperature(value: 25),
            .resetClipColor,
            .markIn,
            .markOut,
            .clearRange
        ])
    }

    @Test func rejectsMissingAndOutOfRangeColorValues() {
        #expect(throws: InvalidAgentPlanError.missingColorValue) {
            try parser.execute(#"{"commands":[{"type":"setClipExposure"}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.outOfRangeColorValue(3)) {
            try parser.execute(#"{"commands":[{"type":"setClipExposure","value":3}]}"#)
        }
    }

    @Test func parsesAudioAndSceneCommands() throws {
        let plan = try parser.execute(
            #"{"commands":[{"type":"selectAudioClip","track":1,"index":2},{"type":"moveSelectedAudioClip","seconds":-1.5},{"type":"trimSelectedAudioClip","edge":"trailing","seconds":2},{"type":"createAudioTrack"},{"type":"deleteAudioTrack","index":2},{"type":"detectScenes"}]}"#
        )

        #expect(plan.commands == [
            .selectAudioClip(track: 1, index: 2),
            .moveSelectedAudioClip(seconds: -1.5),
            .trimSelectedAudioClip(edge: .trailing, seconds: 2),
            .createAudioTrack,
            .deleteAudioTrack(index: 2),
            .detectScenes
        ])
    }

    @Test func rejectsBadAudioClipFields() {
        #expect(throws: InvalidAgentPlanError.invalidNumber("track")) {
            try parser.execute(#"{"commands":[{"type":"selectAudioClip","track":0,"index":1}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.unknownEdge("middle")) {
            try parser.execute(#"{"commands":[{"type":"trimSelectedAudioClip","edge":"middle","seconds":1}]}"#)
        }
    }

    @Test func parsesColorMatch() throws {
        let plan = try parser.execute(#"{"commands":[{"type":"matchColorToClip","index":2}]}"#)

        #expect(plan.commands == [.matchColorToClip(index: 2)])
    }

    @Test func parsesSpeechCleanupKinds() throws {
        let all = try parser.execute(#"{"commands":[{"type":"cleanUpSpeech"}]}"#)
        let retakes = try parser.execute(#"{"commands":[{"type":"cleanUpSpeech","kind":"retake"}]}"#)

        #expect(all.commands == [.cleanUpSpeech(kind: nil, pacing: .natural)])
        #expect(retakes.commands == [.cleanUpSpeech(kind: .retake, pacing: .natural)])
        let tight = try parser.execute(#"{"commands":[{"type":"cleanUpSpeech","pace":"tight"}]}"#)
        #expect(tight.commands == [.cleanUpSpeech(kind: nil, pacing: .tight)])
        #expect(throws: InvalidAgentPlanError.unknownCleanupKind("noise")) {
            try parser.execute(#"{"commands":[{"type":"cleanUpSpeech","kind":"noise"}]}"#)
        }
        #expect(try parser.execute(#"{"commands":[{"type":"selectMedia","index":2}]}"#).commands == [.selectMedia(index: 2)])
        #expect(try parser.execute(#"{"commands":[{"type":"removeMedia","name":"IMG_8925"}]}"#).commands == [.removeMedia(named: "IMG_8925")])
        #expect(try parser.execute(#"{"commands":[{"type":"deleteWord","text":"um"}]}"#).commands == [.deleteWord(text: "um")])
    }

    @Test func rejectsPlayheadCommandWithoutSeconds() {
        #expect(throws: InvalidAgentPlanError.missingTimeSeconds) {
            try parser.execute(#"{"commands":[{"type":"seekPlayhead"}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.unsafeTimeSeconds(-1)) {
            try parser.execute(#"{"commands":[{"type":"splitAtTime","seconds":-1}]}"#)
        }
    }

    @Test func rejectsTitleWithoutTextAndBadClipIndex() {
        #expect(throws: InvalidAgentPlanError.missingTitleText) {
            try parser.execute(#"{"commands":[{"type":"addTitle","text":"  "}]}"#)
        }
        #expect(throws: InvalidAgentPlanError.invalidClipIndex(0)) {
            try parser.execute(#"{"commands":[{"type":"selectClip","index":0}]}"#)
        }
    }

    @Test func parsesReplyAlongsideCommands() throws {
        let plan = try parser.execute(#"{"commands":[{"type":"undo"}],"reply":"Undid it."}"#)

        #expect(plan.commands == [.undo])
        #expect(plan.reply == "Undid it.")
    }

    @Test func rejectsNonJSON() {
        #expect(throws: InvalidAgentPlanError.invalidFormat) {
            try parser.execute("I think you should undo.")
        }
    }
}

@Suite("OpenAI-compatible interpreter")
struct OpenAICompatibleInterpreterTests {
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

    @Test func sendsChatRequestAndParsesPlan() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[{"message":{"content":"{\"commands\":[{\"type\":\"splitAtPlayhead\"}]}"}}]}"#)

        let plan = try await makeInterpreter(client: client).interpret(prompt: "split here")

        #expect(plan.commands == [.splitAtPlayhead])
        let request = try #require(client.requests.first)
        #expect(request.url?.absoluteString == "https://api.example.com/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret-key")
        let body = try #require(request.httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["model"] as? String == "smart-model")
        let messages = try #require(payload["messages"] as? [[String: Any]])
        #expect(messages.count == 2)
        #expect(messages[0]["role"] as? String == "system")
        #expect(messages[1]["content"] as? String == "split here")
        #expect((payload["response_format"] as? [String: Any])?["type"] as? String == "json_object")
        #expect(payload["temperature"] as? Double == 0)
    }

    @Test func loopbackEndpointWorksWithoutAPIKey() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[{"message":{"content":"{\"commands\":[{\"type\":\"undo\"}]}"}}]}"#)
        let interpreter = OpenAICompatibleCommandInterpreter(
            configuration: AgentModelConfiguration(
                endpointURL: "http://127.0.0.1:11434/v1/chat/completions",
                modelName: "llama"
            ),
            httpClient: client
        )

        let plan = try await interpreter.interpret(prompt: "undo")

        #expect(plan.commands == [.undo])
        #expect(client.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func remoteEndpointWithoutAPIKeyIsNotConfigured() async {
        let client = StubHTTPDataClient()
        let interpreter = OpenAICompatibleCommandInterpreter(
            configuration: AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1/chat/completions",
                modelName: "smart-model"
            ),
            httpClient: client
        )

        await #expect(throws: AgentInterpretationError.notConfigured) {
            _ = try await interpreter.interpret(prompt: "undo")
        }
    }

    @Test func configurationRequiresKeyOnlyForRemoteEndpoints() {
        let local = AgentModelConfiguration(
            endpointURL: "http://localhost:1234/v1/chat/completions",
            modelName: "local-model"
        )
        let remote = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "remote-model"
        )

        #expect(local.isConfigured)
        #expect(!local.requiresAPIKey)
        #expect(!remote.isConfigured)
        #expect(remote.requiresAPIKey)
    }

    @Test func sendsConfiguredTemperatureClampedToRange() async throws {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[{"message":{"content":"{\"commands\":[{\"type\":\"undo\"}]}"}}]}"#)
        let interpreter = OpenAICompatibleCommandInterpreter(
            configuration: AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1/chat/completions",
                modelName: "smart-model",
                apiKey: "secret-key",
                temperature: 5
            ),
            httpClient: client
        )

        _ = try await interpreter.interpret(prompt: "undo")

        let body = try #require(client.requests.first?.httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["temperature"] as? Double == 2)
    }

    @Test func unconfiguredThrows() async {
        let interpreter = OpenAICompatibleCommandInterpreter(
            configuration: .empty,
            httpClient: StubHTTPDataClient()
        )
        await #expect(throws: AgentInterpretationError.notConfigured) {
            try await interpreter.interpret(prompt: "undo")
        }
    }

    @Test func httpFailureSurfacesDetail() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"error":{"message":"Bad key"}}"#, statusCode: 401)

        await #expect(throws: AgentInterpretationError.requestFailed(statusCode: 401, detail: "Bad key")) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func emptyChoicesThrows() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[]}"#)

        await #expect(throws: AgentInterpretationError.emptyResponse) {
            try await makeInterpreter(client: client).interpret(prompt: "undo")
        }
    }

    @Test func invalidPlanPropagates() async {
        let client = StubHTTPDataClient()
        client.enqueue(json: #"{"choices":[{"message":{"content":"{\"commands\":[{\"type\":\"explode\"}]}"}}]}"#)

        await #expect(throws: InvalidAgentPlanError.unknownCommand("explode")) {
            try await makeInterpreter(client: client).interpret(prompt: "boom")
        }
    }
}

@Suite("Agent command interpretation")
struct AgentCommandInterpreterTests {
    private let interpreter = InterpretAgentCommandUseCase()

    @Test func parsesFillerCleanup() throws {
        #expect(try interpreter.execute(prompt: "Remove all filler words").commands == [.removeFillerWords])
    }

    @Test func parsesSplit() throws {
        #expect(try interpreter.execute(prompt: "Split at playhead").commands == [.splitAtPlayhead])
    }

    @Test func parsesDeleteClip() throws {
        #expect(try interpreter.execute(prompt: "Delete this clip").commands == [.deleteSelectedClip])
    }

    @Test func parsesClipMoves() throws {
        #expect(try interpreter.execute(prompt: "Move clip left").commands == [.moveSelectedClipLeft])
        #expect(try interpreter.execute(prompt: "Move clip right").commands == [.moveSelectedClipRight])
    }

    @Test func parsesTrimFromEnd() throws {
        #expect(
            try interpreter.execute(prompt: "Trim 2.5 seconds from the end").commands
                == [.trimSelectedTrailing(seconds: 2.5)]
        )
    }

    @Test func parsesTrimFromStart() throws {
        #expect(
            try interpreter.execute(prompt: "Trim 3s from the start").commands
                == [.trimSelectedLeading(seconds: 3)]
        )
    }

    @Test func parsesCaptionVisibility() throws {
        #expect(try interpreter.execute(prompt: "Captions on").commands == [.showCaptions])
        #expect(try interpreter.execute(prompt: "Hide captions").commands == [.hideCaptions])
    }

    @Test func parsesUndoRedoAndTranscribe() throws {
        #expect(try interpreter.execute(prompt: "Undo").commands == [.undo])
        #expect(try interpreter.execute(prompt: "Redo").commands == [.redo])
        #expect(try interpreter.execute(prompt: "Transcribe the clip").commands == [.transcribeSelectedAsset])
    }

    @Test func parsesMultipleCommands() throws {
        #expect(
            try interpreter.execute(prompt: "Undo and turn captions off").commands
                == [.undo, .hideCaptions]
        )
    }

    @Test func parsesPauseCleanup() throws {
        #expect(
            try interpreter.execute(prompt: "their log of pauses and gaps in the video remove").commands
                == [.cleanUpSpeech(kind: .pause, pacing: .natural)]
        )
    }

    @Test func parsesRetakeCleanupAtTightPace() throws {
        #expect(
            try interpreter.execute(prompt: "Cut the retakes, tight pace").commands
                == [.cleanUpSpeech(kind: .retake, pacing: .tight)]
        )
    }

    @Test func parsesGenericSpeechCleanup() throws {
        #expect(
            try interpreter.execute(prompt: "Clean up the speech").commands
                == [.cleanUpSpeech(kind: nil, pacing: .natural)]
        )
    }

    @Test func fillerCleanupDoesNotAlsoTriggerGenericCleanup() throws {
        #expect(
            try interpreter.execute(prompt: "Clean up the filler words").commands
                == [.removeFillerWords]
        )
    }

    @Test func rejectsUnknownPrompt() {
        #expect(throws: UnsupportedAgentRequest.self) {
            try interpreter.execute(prompt: "Make it cinematic")
        }
    }
}

@Suite("Agent chat")
@MainActor
struct AgentChatViewModelTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "AgentChatTests.\(UUID().uuidString)")!
    }

    @Test func autoApplyExecutesCommands() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        await viewModel.send("Split at playhead")
        #expect(actions.executedCommands == ["split"])
        #expect(viewModel.messages.last?.role == .assistant)
    }

    @Test func inspectionRoundFeedsResultsIntoNextRound() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        let sequence = SequenceAgentInterpreter(outcomes: [
            .plan(AgentPlan(commands: [.inspectTimeline], summary: "Read the timeline.")),
            .plan(AgentPlan(commands: [.splitAtTime(seconds: 2)], summary: "Split at 2s."))
        ])
        factory.interpreter = sequence
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: factory)

        await viewModel.send("split the footage into slices")

        let prompts = await sequence.receivedPrompts
        #expect(prompts.count == 2)
        #expect(prompts[1].contains("Timeline: stub."))
        #expect(actions.executedCommands == ["splitAt-2.0"])
    }

    @Test func inspectionRoundStopsAfterEdits() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        let sequence = SequenceAgentInterpreter(outcomes: [
            .plan(AgentPlan(commands: [.inspectTimeline], summary: "Read the timeline.")),
            .plan(AgentPlan(commands: [.splitAtTime(seconds: 2)], summary: "Split at 2s.")),
            .plan(AgentPlan(commands: [.undo], summary: "Undid it."))
        ])
        factory.interpreter = sequence
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: factory)

        await viewModel.send("split the footage")

        let prompts = await sequence.receivedPrompts
        #expect(prompts.count == 2)
        #expect(actions.executedCommands == ["splitAt-2.0"])
    }

    @Test func skippedRoundLetsTheModelRecover() async {
        let actions = StubAgentEditorActions()
        actions.skippedReasons = ["fillers": "Transcribe media first."]
        let factory = StubAgentInterpreterFactory()
        let sequence = SequenceAgentInterpreter(outcomes: [
            .plan(AgentPlan(commands: [.removeFillerWords], summary: "Removed filler words.")),
            .plan(AgentPlan(commands: [.transcribeSelectedAsset, .removeFillerWords], summary: "Transcribed. Removed filler words."))
        ])
        factory.interpreter = sequence
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: factory)

        await viewModel.send("remove fillers")

        let prompts = await sequence.receivedPrompts
        #expect(prompts.count == 2)
        #expect(prompts[1].contains("Transcribe media first."))
        #expect(actions.executedCommands == ["fillers", "transcribe", "fillers"])
    }

    @Test func manualModeProposesUntilApplied() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Undo")
        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.pendingPlan != nil)
        await viewModel.applyPendingPlan()
        #expect(actions.executedCommands == ["undo"])
        #expect(viewModel.pendingPlan == nil)
    }

    @Test func pendingPlanSetsPreviewOnEditor() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Undo")
        #expect(actions.previewPlans.count == 1)
        #expect(actions.previewPlans.first??.commands == [.undo])
    }

    @Test func applyingPendingPlanClearsPreview() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Undo")
        await viewModel.applyPendingPlan()
        #expect(actions.previewPlans.count == 2)
        #expect(actions.previewPlans.last??.commands == nil)
    }

    @Test func discardingPendingPlanClearsPreview() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Undo")
        viewModel.discardPendingPlan()
        #expect(actions.previewPlans.count == 2)
        #expect(actions.previewPlans.last??.commands == nil)
    }

    @Test func discardingProposalDoesNotExecute() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.autoApplyEdits = false
        await viewModel.send("Redo")
        viewModel.discardPendingPlan()
        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.pendingPlan == nil)
    }

    @Test func unsupportedPromptGetsCapabilityReply() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        await viewModel.send("Make it cinematic")
        #expect(viewModel.messages.last?.role == .assistant)
        #expect(viewModel.messages.last?.text == AgentCapabilities.reply)
    }

    @Test func settingsPersistAcrossInstances() {
        let defaults = makeDefaults()
        let first = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: defaults, modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        first.settings.autoApplyEdits = false
        first.settings.detailedReplies = true
        let second = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: defaults, modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        #expect(second.settings == AgentSettings(autoApplyEdits: false, detailedReplies: true))
    }

    @Test func detailedRepliesAddsExplanation() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.settings.detailedReplies = true
        await viewModel.send("Move clip right")
        #expect(viewModel.messages.last?.text.contains("normal edit") == true)
    }

    @Test func sendIgnoresBlankPrompt() async {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        let initialCount = viewModel.messages.count
        await viewModel.send("   ")
        #expect(viewModel.messages.count == initialCount)
    }

    @Test func sendUsesPromptField() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        viewModel.prompt = "Undo"
        await viewModel.send()
        #expect(actions.executedCommands == ["undo"])
    }

    @Test func modelReplyWithoutCommandsIsShownWithoutEditing() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(
                AgentPlan(commands: [], summary: "", reply: "Hello! Tell me what to edit.")
            )
        )
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("Hi")

        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.messages.last?.role == .assistant)
        #expect(viewModel.messages.last?.text == "Hello! Tell me what to edit.")
    }

    @Test func modelReplyAccompaniesExecutedCommands() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(
                AgentPlan(commands: [.undo], summary: "Undid the last edit.", reply: "That was easy.")
            )
        )
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("undo please")

        #expect(actions.executedCommands == ["undo"])
        #expect(viewModel.messages.last?.text == "That was easy.")
    }

    @Test func modelInterpreterPlanIsApplied() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(AgentPlan(commands: [.undo], summary: "Undo."))
        )
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("please undo")

        #expect(actions.executedCommands == ["undo"])
    }

    @Test func unknownModelCommandIsRejectedWithoutFallback() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(outcome: .invalidPlan)
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("Undo")

        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.messages.last?.role == .assistant)
        #expect(viewModel.messages.last?.text == AgentCapabilities.reply)
    }

    @Test func modelRequestFailureFallsBackToOfflineParser() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(outcome: .requestFailure)
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("Undo")

        #expect(actions.executedCommands == ["undo"])
    }

    @Test func modelRequestFailureSurfacesModelErrorWhenOfflineParserCannotHelp() async {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(outcome: .requestFailure)
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("Make it cinematic")

        #expect(viewModel.messages.last?.role == .error)
        #expect(
            viewModel.messages.last?.text
                == AgentInterpretationError.requestFailed(statusCode: 500, detail: nil).localizedDescription
        )
    }

    @Test func testingModelConnectionReportsSuccess() async {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(AgentPlan(commands: [.undo], summary: "Undid the last edit."))
        )
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.testModelConnection(
            configuration: AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1/chat/completions",
                modelName: "m",
                apiKey: "k"
            )
        )

        #expect(viewModel.modelConnectionResult == .success("Connected. The model replied: Undid the last edit."))
        #expect(!viewModel.isTestingModelConnection)
        #expect(factory.receivedConfigurations.last?.modelName == "m")
    }

    @Test func testingModelConnectionReportsServerError() async {
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(outcome: .requestFailure)
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.testModelConnection(
            configuration: AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1/chat/completions",
                modelName: "m",
                apiKey: "k"
            )
        )

        #expect(
            viewModel.modelConnectionResult
                == .failure(AgentInterpretationError.requestFailed(statusCode: 500, detail: nil).localizedDescription)
        )
    }

    @Test func testingModelConnectionWithoutInterpreterExplainsConfiguration() async {
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )

        await viewModel.testModelConnection(configuration: .empty)

        #expect(viewModel.modelConnectionResult == .failure("Set an endpoint URL, a model and an API key first."))
    }

    @Test func savingModelSettingsPersistsAndRebuildsInterpreter() {
        let store = StubAgentModelConfigurationStore()
        let factory = StubAgentInterpreterFactory()
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: store,
            interpreterFactory: factory
        )
        viewModel.isShowingModelSettings = true
        viewModel.modelConfiguration = AgentModelConfiguration(
            endpointURL: "https://api.example.com/v1/chat/completions",
            modelName: "m",
            apiKey: "k"
        )

        viewModel.saveModelSettings()

        #expect(store.savedConfigurations == [viewModel.modelConfiguration])
        #expect(factory.receivedConfigurations.count == 2)
        #expect(!viewModel.isShowingModelSettings)
        #expect(viewModel.modelSettingsError == nil)
    }

    @Test func modelSettingsSaveFailureKeepsSheetOpen() {
        let store = StubAgentModelConfigurationStore()
        store.saveError = StubAgentSettingsFailure()
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: store,
            interpreterFactory: StubAgentInterpreterFactory()
        )
        viewModel.isShowingModelSettings = true

        viewModel.saveModelSettings()

        #expect(viewModel.modelSettingsError == "Could not save")
        #expect(viewModel.isShowingModelSettings)
    }

    @Test func executesEveryCommandKind() async {
        let actions = StubAgentEditorActions()
        let viewModel = AgentChatViewModel(editor: actions, memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())
        await viewModel.send(
            "remove filler words, split at playhead, delete clip, move clip left, "
                + "trim 2 seconds, captions off, transcribe, redo"
        )
        #expect(
            actions.executedCommands.joined(separator: ",")
                == "fillers,split,delete,moveLeft,redo,transcribe,captionsOff,trim-trailing--2.0"
        )
    }

    @Test func autoAllowCategoriesToggleBothWays() {
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: StubAgentMemoryStore(), defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())

        viewModel.setCategoryAutoAllowed(false, for: .editing)
        #expect(!viewModel.isCategoryAutoAllowed(.editing))

        viewModel.setCategoryAutoAllowed(true, for: .editing)
        #expect(viewModel.isCategoryAutoAllowed(.editing))
    }

    @Test func manualModeProposalIncludesTheModelReply() async {
        let actions = StubAgentEditorActions()
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(
                AgentPlan(commands: [.undo], summary: "Undo the last edit.", reply: "Sure thing.")
            )
        )
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )
        viewModel.settings.autoApplyEdits = false

        await viewModel.send("undo")

        #expect(actions.executedCommands.isEmpty)
        #expect(viewModel.messages.last?.text == "Sure thing. Undo the last edit. Apply? Auto-apply edits is off.")
    }

    @Test func conversationSaveFailureIsSurfaced() {
        let store = FailingAgentConversationStore()
        store.saveError = StubAgentSettingsFailure()
        let viewModel = AgentChatViewModel(
            editor: StubAgentEditorActions(),
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory(),
            conversationStore: store
        )

        viewModel.newChat()

        #expect(viewModel.conversationError == "Could not save")
    }

    @Test func memorySaveFailureIsSurfaced() {
        let memoryStore = StubAgentMemoryStore()
        memoryStore.saveError = StubAgentSettingsFailure()
        let viewModel = AgentChatViewModel(editor: StubAgentEditorActions(), memoryStore: memoryStore, defaults: makeDefaults(), modelConfigurationStore: StubAgentModelConfigurationStore(), interpreterFactory: StubAgentInterpreterFactory())

        viewModel.clearMemory()

        #expect(viewModel.memoryError == "Could not save")
    }

    @Test func replyCombinesAnswersWithPerformedAndSkippedCommands() async {
        let actions = StubAgentEditorActions()
        actions.skippedReasons = ["fillers": "Transcribe media first."]
        let factory = StubAgentInterpreterFactory()
        factory.interpreter = StubAgentInterpreter(
            outcome: .plan(
                AgentPlan(
                    commands: [.inspectTimeline, .splitAtTime(seconds: 2), .removeFillerWords],
                    summary: "Looked at the timeline and edited."
                )
            )
        )
        let viewModel = AgentChatViewModel(
            editor: actions,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: factory
        )

        await viewModel.send("inspect the timeline, split at 2s and remove fillers")

        let reply = viewModel.messages.last?.text
        #expect(reply?.contains("Split at 2.0s.") == true)
        #expect(reply?.contains("inspectTimeline: Timeline: stub.") == true)
        #expect(reply?.contains("Not done: Transcribe media first.") == true)
    }
}
