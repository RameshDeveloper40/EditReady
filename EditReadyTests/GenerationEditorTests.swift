import Foundation
import Synchronization
import Testing
@testable import EditReady

private enum StubGenerationOutcome: Sendable {
    case artifact
    case failure
    case holdUntilCancelled
}

private struct StubVideoProvider: VideoGenerationProvider {
    let providerName = "stub-video"
    let outcome: StubGenerationOutcome

    func generateVideo(_ request: VideoGenerationRequest) async throws -> GenerationArtifact {
        switch outcome {
        case .artifact:
            return GenerationArtifact(
                capability: .video,
                fileURL: URL(fileURLWithPath: "/tmp/generated-video.mp4")
            )
        case .failure:
            throw StubGenerationFailure()
        case .holdUntilCancelled:
            while !Task.isCancelled {
                await Task.yield()
            }
            throw CancellationError()
        }
    }
}

private struct StubSpeechProvider: SpeechGenerationProvider {
    let providerName = "stub-speech"

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(
            capability: .speech,
            fileURL: URL(fileURLWithPath: "/tmp/generated-speech.mp3")
        )
    }
}

private final class RecordingSpeechProvider: SpeechGenerationProvider, Sendable {
    let providerName = "stub-speech"
    private let recorded = Mutex<[SpeechGenerationRequest]>([])

    var requests: [SpeechGenerationRequest] {
        recorded.withLock { $0 }
    }

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        recorded.withLock { $0.append(request) }
        return GenerationArtifact(
            capability: .speech,
            fileURL: URL(fileURLWithPath: "/tmp/generated-speech.mp3")
        )
    }
}

private struct StubMusicProvider: MusicGenerationProvider {
    let providerName = "stub-music"

    func generateMusic(_ request: MusicGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(
            capability: .music,
            fileURL: URL(fileURLWithPath: "/tmp/generated-music.m4a")
        )
    }
}

private struct StubImageProvider: ImageGenerationProvider {
    let providerName = "stub-image"

    func generateImage(_ request: ImageGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(
            capability: .image,
            fileURL: URL(fileURLWithPath: "/tmp/generated-image.png")
        )
    }
}

private struct StubGenerationFailure: LocalizedError {
    var errorDescription: String? { "Generation exploded" }
}

@Suite("Editor generation flow")
@MainActor
struct GenerationEditorTests {
    private func waitForGenerationToFinish(_ viewModel: EditorViewModel) async {
        for _ in 0..<500 where viewModel.generationTask != nil {
            await Task.yield()
        }
    }

    private func startAndApprove(_ viewModel: EditorViewModel, allowAlways: Bool = false) async {
        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: allowAlways)
        await waitForGenerationToFinish(viewModel)
    }

    @Test func prepareLoadsConfigurationAndBuildsProviders() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "My Agent",
            baseURL: "https://agent.example.com/generate",
            apiKey: "key",
            modelIDs: [.video: "video-model"]
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [StubVideoProvider(outcome: .artifact)]
        )
        let viewModel = harness.makeViewModel()

        await viewModel.prepareGeneration()

        #expect(viewModel.generation.configuration.apiKey == "key")
        #expect(viewModel.generation.configuration.endpointURL?.host() == "agent.example.com")
        #expect(viewModel.generation.selectedProviderName == "stub-video")
        #expect(viewModel.hasGenerationProvider)
        #expect(viewModel.generationProviderNames == ["stub-video"])
        viewModel.tearDown()
    }

    @Test func prepareSurfacesStoreError() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.loadError = StubGenerationFailure()
        let viewModel = harness.makeViewModel()

        await viewModel.prepareGeneration()

        #expect(viewModel.generation.errorMessage == "Generation exploded")
        viewModel.tearDown()
    }

    @Test func saveSettingsPersistsAndRebuildsProviders() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        viewModel.generation.configuration = GenerationConfiguration(
            serviceName: "Studio Agent",
            baseURL: "https://agent.example.com/generate",
            apiKey: "new-key",
            modelIDs: [.video: "video-model"]
        )
        viewModel.generation.isShowingSettings = true

        await viewModel.saveGenerationSettings()

        #expect(harness.generationConfigurationStore.savedAPIKeys == ["new-key"])
        #expect(harness.generationConfigurationStore.savedEndpoints == ["https://agent.example.com/generate"])
        #expect(harness.generationConfigurationStore.savedServiceNames == ["Studio Agent"])
        #expect(harness.generationConfigurationStore.savedModelIDs.count == GenerationCapability.allCases.count)
        #expect(harness.generationProviderFactory.receivedConfigurations.last?.apiKey == "new-key")
        #expect(!viewModel.generation.isShowingSettings)
        #expect(viewModel.generation.errorMessage == nil)
        viewModel.tearDown()
    }

    @Test func saveSettingsSurfacesStoreError() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.saveError = StubGenerationFailure()
        let viewModel = harness.makeViewModel()
        viewModel.generation.isShowingSettings = true

        await viewModel.saveGenerationSettings()

        #expect(viewModel.generation.errorMessage == "Generation exploded")
        #expect(viewModel.generation.isShowingSettings)
        viewModel.tearDown()
    }

    @Test func startGenerationImportsAndPlacesVideoClip() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            apiKey: "key",
            modelIDs: [.video: "fal-ai/video"]
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [StubVideoProvider(outcome: .artifact)]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.prompt = "  A mountain sunrise  "

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .finished("generated-video"))
        #expect(viewModel.assets.count == 1)
        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.clips.first?.assetID == viewModel.assets.first?.id)
        viewModel.tearDown()
    }

    @Test func startGenerationPlacesAudioOnAudioTrack() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            apiKey: "key",
            modelIDs: [.speech: "fal-ai/speech"]
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            speechProviders: [StubSpeechProvider()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .speech
        viewModel.generation.prompt = "Narration text"

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .finished("generated-speech"))
        #expect(viewModel.timeline.allAudioClips.count == 1)
        viewModel.tearDown()
    }

    @Test func musicGenerationAddsAudioAssetWithItsDuration() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            musicProviders: [StubMusicProvider()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .music
        viewModel.generation.prompt = "Warm piano bed"

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .finished("generated-music"))
        #expect(viewModel.assets.map(\.kind) == [.audio])
        let audioClip = viewModel.timeline.allAudioClips.first
        #expect(audioClip?.sourceRange.duration == 5)
        #expect(audioClip?.assetID == viewModel.assets.first?.id)
        viewModel.tearDown()
    }

    @Test func imageGenerationMaterializesStillAndPlacesClip() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            imageProviders: [StubImageProvider()]
        )
        harness.stillImageMaterializer.materializedURL = URL(fileURLWithPath: "/tmp/materialized-still.mov")
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .image
        viewModel.generation.prompt = "A poster"

        await startAndApprove(viewModel)

        #expect(harness.stillImageMaterializer.materializedImageURLs == [URL(fileURLWithPath: "/tmp/generated-image.png")])
        #expect(harness.stillImageMaterializer.materializedDurations == [5])
        #expect(viewModel.generation.phase == .finished("materialized-still"))
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func imageMaterializationFailureMarksPhaseFailed() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            imageProviders: [StubImageProvider()]
        )
        harness.stillImageMaterializer.error = StubGenerationFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .image
        viewModel.generation.prompt = "A poster"

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .failed("Generation exploded"))
        #expect(viewModel.assets.isEmpty)
        #expect(viewModel.timeline.isEmpty)
        viewModel.tearDown()
    }

    @Test func speechGenerationPassesVoiceAndSavesScript() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        let speechProvider = RecordingSpeechProvider()
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            speechProviders: [speechProvider]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .speech
        viewModel.generation.voiceIdentifier = "warm"
        viewModel.generation.prompt = "Hello world"

        await startAndApprove(viewModel)

        #expect(speechProvider.requests.first?.text == "Hello world")
        #expect(speechProvider.requests.first?.voiceIdentifier == "warm")
        #expect(harness.settingsRepository.lastSpeechScript == "Hello world")
        viewModel.tearDown()
    }

    @Test func savedScriptRestoresWhenSelectingSpeechWithoutClobberingTypedPrompt() async {
        let harness = TestHarness()
        harness.settingsRepository.lastSpeechScript = "Saved narration"
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()

        viewModel.selectGenerationCapability(.speech)
        #expect(viewModel.generation.prompt == "Saved narration")

        viewModel.generation.prompt = "Typed narration"
        viewModel.selectGenerationCapability(.video)
        viewModel.selectGenerationCapability(.speech)
        #expect(viewModel.generation.prompt == "Typed narration")
        viewModel.tearDown()
    }

    @Test func startGenerationRequiresPrompt() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        viewModel.generation.prompt = "   "

        viewModel.startGeneration()

        #expect(viewModel.generation.errorMessage == "Describe what you want to generate first.")
        #expect(viewModel.generation.phase == .idle)
        #expect(viewModel.generationTask == nil)
        viewModel.tearDown()
    }

    @Test func startGenerationWithoutProviderExplainsConfiguration() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        viewModel.generation.prompt = "A clip"

        viewModel.startGeneration()

        #expect(viewModel.generation.errorMessage?.contains("Configure your generation agent endpoint") == true)
        #expect(viewModel.generation.phase == .idle)
        viewModel.tearDown()
    }

    @Test func providerFailureMarksPhaseFailed() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            apiKey: "key",
            modelIDs: [.video: "fal-ai/video"]
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [StubVideoProvider(outcome: .failure)]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.prompt = "A clip"

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .failed("Generation exploded"))
        #expect(viewModel.errorMessage == "Generation exploded")
        #expect(viewModel.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func cancellingMarksPhaseCancelled() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            apiKey: "key",
            modelIDs: [.video: "fal-ai/video"]
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [StubVideoProvider(outcome: .holdUntilCancelled)]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.prompt = "A clip"

        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: false)
        viewModel.cancelGeneration()
        await waitForGenerationToFinish(viewModel)

        #expect(viewModel.generation.phase == .cancelled)
        #expect(viewModel.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func selectingCapabilityResetsProviderSelection() async {
        let harness = TestHarness()
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [StubVideoProvider(outcome: .artifact)],
            speechProviders: [StubSpeechProvider()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()

        viewModel.selectGenerationCapability(.speech)

        #expect(viewModel.generation.capability == .speech)
        #expect(viewModel.generation.selectedProviderName == "stub-speech")
        viewModel.tearDown()
    }
}
