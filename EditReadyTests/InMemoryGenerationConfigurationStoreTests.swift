import Foundation
import Testing
@testable import EditReady

@Suite("In-memory generation configuration store")
struct InMemoryGenerationConfigurationStoreTests {
    @Test func storesEachSetting() throws {
        let store = InMemoryGenerationConfigurationStore()
        #expect(try store.load() == .empty)

        try store.saveAPIKey("key")
        try store.saveEndpoint("https://agent.example.com/generate")
        try store.saveServiceName("Agent")
        try store.saveModelID("video-model", for: .video)

        let loaded = try store.load()
        #expect(loaded.apiKey == "key")
        #expect(loaded.baseURL == "https://agent.example.com/generate")
        #expect(loaded.serviceName == "Agent")
        #expect(loaded.modelID(for: .video) == "video-model")
        #expect(loaded.modelID(for: .image) == nil)
    }

    @Test func nilAPIKeyClearsTheStoredValue() throws {
        let store = InMemoryGenerationConfigurationStore()
        try store.saveAPIKey("key")

        try store.saveAPIKey(nil)

        #expect(try store.load().apiKey == nil)
    }
}
