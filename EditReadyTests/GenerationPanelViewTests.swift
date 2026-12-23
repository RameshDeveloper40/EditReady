import Foundation
import SwiftUI
import Testing
@testable import EditReady

private struct PanelTestFailure: LocalizedError {
    var errorDescription: String? { "Panel failure" }
}

private struct PanelSpeechProvider: SpeechGenerationProvider {
    let providerName = "panel-speech"

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .speech, fileURL: URL(fileURLWithPath: "/tmp/panel-speech.mp3"))
    }
}

@Suite("Generation panel view")
@MainActor
struct GenerationPanelViewTests {
    private func makeViewModel(_ harness: TestHarness) async -> EditorViewModel {
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        return viewModel
    }

    private func makeConfiguredViewModel(_ harness: TestHarness) async -> EditorViewModel {
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            speechProviders: [PanelSpeechProvider()]
        )
        let viewModel = await makeViewModel(harness)
        await viewModel.prepareGeneration()
        viewModel.selectGenerationCapability(.speech)
        viewModel.generation.prompt = "Read the intro"
        return viewModel
    }

    @Test(arguments: GenerationCapability.allCases)
    func rendersGeneratorForEachCapability(capability: GenerationCapability) async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)

        viewModel.selectGenerationCapability(capability)
        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.capability == capability)
        viewModel.tearDown()
    }

    @Test func rendersGeneratorWithoutProvider() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        await viewModel.prepareGeneration()

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(!viewModel.hasGenerationProvider)
        #expect(!viewModel.canStartGeneration)
        viewModel.tearDown()
    }

    @Test func rendersGeneratorWithProviderAndPrompt() async {
        let harness = TestHarness()
        let viewModel = await makeConfiguredViewModel(harness)
        viewModel.generation.voiceIdentifier = "voice-1"

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.hasGenerationProvider)
        #expect(viewModel.canStartGeneration)
        #expect(viewModel.generation.selectedProviderName == "panel-speech")
        viewModel.tearDown()
    }

    @Test func rendersApprovalCardAfterStartingGeneration() async {
        let harness = TestHarness()
        let viewModel = await makeConfiguredViewModel(harness)

        viewModel.startGeneration()

        #expect(viewModel.generation.pendingApproval?.capability == .speech)
        #expect(viewModel.generation.pendingApproval?.providerName == "panel-speech")
        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        viewModel.cancelPendingGeneration()
        #expect(viewModel.generation.pendingApproval == nil)
        viewModel.tearDown()
    }

    @Test func rendersApprovalCardWithoutProviderName() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        viewModel.generation.pendingApproval = GenerationApprovalRequest(
            capability: .image,
            prompt: "A misty mountain at dawn",
            providerName: nil
        )

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.pendingApproval?.providerName == nil)
        viewModel.tearDown()
    }

    @Test func rendersEveryPhase() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        let phases: [GenerationPhase] = [
            .running(.video),
            .finished("sunset.mp4"),
            .cancelled,
            .failed("The provider is offline.")
        ]

        for phase in phases {
            viewModel.generation.phase = phase
            ViewHost.render(GenerationPanelView(viewModel: viewModel))
        }

        viewModel.tearDown()
    }

    @Test func rendersErrorMessage() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        viewModel.generation.errorMessage = "Something went wrong while generating."

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func rendersPrepareFailure() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.loadError = PanelTestFailure()
        let viewModel = await makeViewModel(harness)

        await viewModel.prepareGeneration()

        #expect(viewModel.generation.errorMessage == "Panel failure")
        ViewHost.render(GenerationPanelView(viewModel: viewModel))
        viewModel.tearDown()
    }

    @Test func rendersSettingsWithEmptyConfiguration() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        viewModel.generation.isShowingSettings = true

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.isShowingSettings)
        viewModel.tearDown()
    }

    @Test func rendersSettingsWithConfigurationAndError() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate",
            apiKey: "test-key",
            modelIDs: [.speech: "voice-model", .video: "video-model"]
        )
        let viewModel = await makeViewModel(harness)
        viewModel.generation.isShowingSettings = true
        viewModel.generation.configuration = harness.generationConfigurationStore.configuration
        viewModel.generation.errorMessage = "Could not save the API key."

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.configuration.modelIDs[.speech] == "voice-model")
        viewModel.tearDown()
    }

    @Test func rendersSettingsWithAutoAllowEnabled() async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        await viewModel.setGenerationAutoAllowed(true, for: .video)
        viewModel.generation.isShowingSettings = true

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.isGenerationAutoAllowed(.video))
        #expect(!viewModel.isGenerationAutoAllowed(.image))
        viewModel.tearDown()
    }

    @Test(arguments: GenerationCapability.allCases)
    func rendersApprovalCardForEachCapability(capability: GenerationCapability) async {
        let harness = TestHarness()
        let viewModel = await makeViewModel(harness)
        viewModel.generation.pendingApproval = GenerationApprovalRequest(
            capability: capability,
            prompt: "Generate a short clip",
            providerName: "agent"
        )

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.pendingApproval?.capability == capability)
        viewModel.tearDown()
    }

    @Test func rendersRunningSpeechGeneration() async {
        let harness = TestHarness()
        let viewModel = await makeConfiguredViewModel(harness)
        viewModel.generation.phase = .running(.speech)
        viewModel.generation.voiceIdentifier = "voice-1"

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.phase.isRunning)
        #expect(viewModel.generation.capability == .speech)
        viewModel.tearDown()
    }

    @Test func rendersSpeechScriptPrefill() async {
        let harness = TestHarness()
        harness.settingsRepository.lastSpeechScript = "Welcome to the show."
        let viewModel = await makeViewModel(harness)
        await viewModel.prepareGeneration()

        viewModel.selectGenerationCapability(.speech)

        #expect(viewModel.generation.prompt == "Welcome to the show.")
        ViewHost.render(GenerationPanelView(viewModel: viewModel))
        viewModel.tearDown()
    }

    @Test func rendersGenerateDisabledWithoutPrompt() async {
        let harness = TestHarness()
        let viewModel = await makeConfiguredViewModel(harness)
        viewModel.generation.prompt = "   "

        ViewHost.render(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.hasGenerationProvider)
        #expect(!viewModel.canStartGeneration)
        viewModel.tearDown()
    }

    @Test func hostsPanelInWindowAndPreparesGeneration() async {
        let harness = TestHarness()
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        let viewModel = await makeViewModel(harness)

        ViewHost.hostInWindow(GenerationPanelView(viewModel: viewModel))

        #expect(viewModel.generation.configuration == harness.generationConfigurationStore.configuration)
        viewModel.tearDown()
    }

    private func waitUntil(_ condition: () -> Bool) {
        for _ in 0..<40 {
            if condition() { return }
            ViewHost.drainRunLoop(seconds: 0.05)
        }
    }





}
