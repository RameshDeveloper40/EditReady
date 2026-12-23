import Foundation
import Testing
@testable import EditReady

private struct AgentConfigFailure: LocalizedError {
    var errorDescription: String? { "Secret store failed" }
}

private final class FailingSecretStore: SecretStoring {
    var readError: Error?
    var saveError: Error?

    func read() throws -> String? {
        if let readError { throw readError }
        return nil
    }

    func save(_ secret: String?) throws {
        if let saveError { throw saveError }
    }

    func delete() throws {}
}

private final class RecordingAgentConfigSecretStore: SecretStoring {
    var secret: String?
    private(set) var saveCount = 0

    func read() throws -> String? { secret }

    func save(_ secret: String?) throws {
        self.secret = secret
        saveCount += 1
    }

    func delete() throws { secret = nil }
}

@Suite("Local agent model configuration store")
struct LocalAgentModelConfigurationStoreTests {
    private func makeStore() -> (store: LocalAgentModelConfigurationStore, defaults: UserDefaults, secretStore: RecordingAgentConfigSecretStore, suiteName: String) {
        let suiteName = "LocalAgentModelConfigurationStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let secretStore = RecordingAgentConfigSecretStore()
        return (
            LocalAgentModelConfigurationStore(defaults: defaults, secretStore: secretStore),
            defaults,
            secretStore,
            suiteName
        )
    }

    @Test func freshDefaultsLoadAnEmptyConfiguration() throws {
        let (store, _, _, suiteName) = makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        #expect(try store.load() == .empty)
    }

    @Test func savedConfigurationRoundTripsTrimmed() throws {
        let (store, _, secretStore, suiteName) = makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        try store.save(
            AgentModelConfiguration(
                endpointURL: "  https://api.example.com/v1  ",
                modelName: "  smart-model  ",
                apiKey: "secret-key",
                temperature: 1.5
            )
        )
        let loaded = try store.load()

        #expect(loaded.endpointURL == "https://api.example.com/v1")
        #expect(loaded.modelName == "smart-model")
        #expect(loaded.apiKey == "secret-key")
        #expect(loaded.temperature == 1.5)
        #expect(secretStore.secret == "secret-key")
        #expect(secretStore.saveCount == 1)
    }

    @Test func temperatureIsClampedOnSave() throws {
        let (store, _, _, suiteName) = makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }

        try store.save(AgentModelConfiguration(temperature: 5))
        #expect(try store.load().temperature == 2)

        try store.save(AgentModelConfiguration(temperature: -3))
        #expect(try store.load().temperature == 0)
    }

    @Test func emptyStringsRemoveStoredDefaults() throws {
        let (store, _, _, suiteName) = makeStore()
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        try store.save(
            AgentModelConfiguration(
                endpointURL: "https://api.example.com/v1",
                modelName: "smart-model"
            )
        )

        try store.save(AgentModelConfiguration(endpointURL: "   ", modelName: ""))

        let loaded = try store.load()
        #expect(loaded.endpointURL == nil)
        #expect(loaded.modelName == nil)
    }

    @Test func readFailurePropagates() {
        let defaults = UserDefaults(suiteName: "LocalAgentModelConfigurationStoreTests.\(UUID().uuidString)")!
        let secretStore = FailingSecretStore()
        secretStore.readError = AgentConfigFailure()
        let store = LocalAgentModelConfigurationStore(defaults: defaults, secretStore: secretStore)

        #expect(throws: AgentConfigFailure.self) {
            try store.load()
        }
    }

    @Test func saveFailurePropagates() {
        let defaults = UserDefaults(suiteName: "LocalAgentModelConfigurationStoreTests.\(UUID().uuidString)")!
        let secretStore = FailingSecretStore()
        secretStore.saveError = AgentConfigFailure()
        let store = LocalAgentModelConfigurationStore(defaults: defaults, secretStore: secretStore)

        #expect(throws: AgentConfigFailure.self) {
            try store.save(AgentModelConfiguration(apiKey: "key"))
        }
    }
}

@Suite("In-memory agent model configuration store")
struct InMemoryAgentModelConfigurationStoreTests {
    @Test func startsEmptyAndKeepsTheLastSavedConfiguration() throws {
        let store = InMemoryAgentModelConfigurationStore()
        #expect(try store.load() == .empty)

        let configuration = AgentModelConfiguration(
            endpointURL: "http://localhost:11434/v1",
            modelName: "llama",
            apiKey: nil,
            temperature: 0.4
        )
        try store.save(configuration)

        #expect(try store.load() == configuration)
    }
}
