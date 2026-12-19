import Foundation
import Testing
@testable import EditReady

@Suite("Generation provider registry")
struct GenerationProviderRegistryTests {
    @Test func emptyRegistryHasNoProviders() {
        let registry = GenerationProviderRegistry()

        for capability in GenerationCapability.allCases {
            #expect(!registry.hasProviders(for: capability))
            #expect(registry.availableProviderNames(for: capability).isEmpty)
        }
    }

    @Test func emptyRegistryThrowsNoProviderAvailable() {
        let registry = GenerationProviderRegistry()

        #expect(throws: GenerationProviderError.noProviderAvailable(.video)) {
            _ = try registry.videoProvider()
        }
        #expect(throws: GenerationProviderError.noProviderAvailable(.speech)) {
            _ = try registry.speechProvider()
        }
    }

    @Test func unknownProviderNameThrows() {
        let registry = GenerationProviderRegistry(videoProviders: [StubVideoGenerationProvider(providerName: "alpha")])

        #expect(throws: GenerationProviderError.unknownProvider(name: "beta", capability: .video)) {
            _ = try registry.videoProvider(named: "beta")
        }
    }

    @Test func lookupByCapabilityReturnsMatchingProvider() throws {
        let registry = GenerationProviderRegistry(
            videoProviders: [StubVideoGenerationProvider(providerName: "video")],
            imageProviders: [StubImageGenerationProvider(providerName: "image")],
            musicProviders: [StubMusicGenerationProvider(providerName: "music")],
            speechProviders: [StubSpeechGenerationProvider(providerName: "speech")]
        )

        #expect(try registry.videoProvider().providerName == "video")
        #expect(try registry.imageProvider().providerName == "image")
        #expect(try registry.musicProvider().providerName == "music")
        #expect(try registry.speechProvider().providerName == "speech")
    }

    @Test func defaultSelectionIsDeterministic() throws {
        let registry = GenerationProviderRegistry(
            videoProviders: [
                StubVideoGenerationProvider(providerName: "zeta"),
                StubVideoGenerationProvider(providerName: "alpha")
            ]
        )

        #expect(registry.availableProviderNames(for: .video) == ["alpha", "zeta"])
        #expect(try registry.videoProvider().providerName == "alpha")
        #expect(try registry.videoProvider(named: "zeta").providerName == "zeta")
    }

    @Test func duplicateProviderNamesKeepFirst() {
        let registry = GenerationProviderRegistry(
            videoProviders: [
                StubVideoGenerationProvider(providerName: "same", marker: "first"),
                StubVideoGenerationProvider(providerName: "same", marker: "second")
            ]
        )

        #expect(registry.availableProviderNames(for: .video) == ["same"])
        #expect((try? registry.videoProvider(named: "same"))?.providerName == "same")
    }

    @Test func providersAreScopedPerCapability() {
        let registry = GenerationProviderRegistry(speechProviders: [StubSpeechGenerationProvider(providerName: "speech")])

        #expect(registry.hasProviders(for: .speech))
        #expect(!registry.hasProviders(for: .video))
        #expect(!registry.hasProviders(for: .image))
        #expect(!registry.hasProviders(for: .music))
    }
}

private struct StubVideoGenerationProvider: VideoGenerationProvider {
    let providerName: String
    var marker: String = ""

    func generateVideo(_ request: VideoGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .video, fileURL: URL(fileURLWithPath: "/tmp/\(providerName)-\(marker).mp4"))
    }
}

private struct StubImageGenerationProvider: ImageGenerationProvider {
    let providerName: String

    func generateImage(_ request: ImageGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .image, fileURL: URL(fileURLWithPath: "/tmp/\(providerName).png"))
    }
}

private struct StubMusicGenerationProvider: MusicGenerationProvider {
    let providerName: String

    func generateMusic(_ request: MusicGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .music, fileURL: URL(fileURLWithPath: "/tmp/\(providerName).m4a"))
    }
}

private struct StubSpeechGenerationProvider: SpeechGenerationProvider {
    let providerName: String

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .speech, fileURL: URL(fileURLWithPath: "/tmp/\(providerName).aiff"))
    }
}
