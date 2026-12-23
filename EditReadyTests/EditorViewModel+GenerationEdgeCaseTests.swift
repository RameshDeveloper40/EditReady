import Foundation
import Testing
@testable import EditReady

private struct GenerationEdgeFailure: LocalizedError {
    var errorDescription: String? { "Generation edge failure" }
}

private struct FixedSpeechProviderForGenerationTests: SpeechGenerationProvider {
    let providerName = "fixed-speech"

    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .speech, fileURL: URL(fileURLWithPath: "/tmp/generated-speech.mp3"))
    }
}

private struct FixedVideoProviderForGenerationTests: VideoGenerationProvider {
    let providerName = "fixed-video"

    func generateVideo(_ request: VideoGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .video, fileURL: URL(fileURLWithPath: "/tmp/generated-video.mp4"))
    }
}

private struct FixedMusicProviderForGenerationTests: MusicGenerationProvider {
    let providerName = "fixed-music"

    func generateMusic(_ request: MusicGenerationRequest) async throws -> GenerationArtifact {
        GenerationArtifact(capability: .music, fileURL: URL(fileURLWithPath: "/tmp/generated-music.m4a"))
    }
}

@Suite("Editor generation edge cases")
@MainActor
struct EditorGenerationEdgeCaseTests {
    private func waitForGenerationToFinish(_ viewModel: EditorViewModel) async {
        for _ in 0..<500 where viewModel.generationTask != nil {
            await Task.yield()
        }
    }

    private func startAndApprove(_ viewModel: EditorViewModel) async {
        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: false)
        await waitForGenerationToFinish(viewModel)
    }

    @Test func canStartGenerationReflectsPromptProviderAndPendingApproval() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        #expect(!viewModel.canStartGeneration)
        viewModel.generation.prompt = "A clip"
        #expect(!viewModel.canStartGeneration)

        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [FixedVideoProviderForGenerationTests()]
        )
        await viewModel.prepareGeneration()
        #expect(viewModel.canStartGeneration)

        viewModel.startGeneration()
        #expect(viewModel.generation.pendingApproval != nil)
        #expect(!viewModel.canStartGeneration)
        viewModel.cancelPendingGeneration()
        #expect(viewModel.canStartGeneration)
        viewModel.tearDown()
    }

    @Test func startGenerationIsIgnoredWhileApprovalIsPending() async {
        let harness = TestHarness()
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [FixedVideoProviderForGenerationTests()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.prompt = "A clip"
        viewModel.startGeneration()
        let firstRequest = viewModel.generation.pendingApproval

        viewModel.startGeneration()

        #expect(viewModel.generation.pendingApproval == firstRequest)
        viewModel.tearDown()
    }

    @Test func approvingWithoutAPendingRequestDoesNothing() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()

        await viewModel.approvePendingGeneration(allowAlways: false)

        #expect(viewModel.generationTask == nil)
        #expect(viewModel.generation.phase == .idle)
        viewModel.tearDown()
    }

    @Test func cancellingWithoutARunningTaskDoesNothing() {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()

        viewModel.cancelGeneration()

        #expect(viewModel.generation.phase == .idle)
        viewModel.tearDown()
    }

    @Test func autoAllowHelpersMirrorThePolicy() {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()

        #expect(!viewModel.isGenerationAutoAllowed(.image))
        viewModel.applyGenerationAutoAllow(true, for: .image)

        #expect(viewModel.isGenerationAutoAllowed(.image))
        #expect(!viewModel.isGenerationAutoAllowed(.video))
        viewModel.tearDown()
    }

    @Test func generatedMediaThatCannotBeImportedFailsThePhase() async {
        let harness = TestHarness()
        harness.mediaLibrary.importError = GenerationEdgeFailure()
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            videoProviders: [FixedVideoProviderForGenerationTests()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.prompt = "A clip"

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .failed("The generated media could not be imported."))
        #expect(viewModel.assets.isEmpty)
        viewModel.tearDown()
    }

    @Test func generatedAudioThatCannotBePlacedFailsThePhase() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            musicProviders: [FixedMusicProviderForGenerationTests()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAudioAssetToTimeline(MediaAsset(name: "Bed", duration: 5, kind: .audio))
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .music
        viewModel.generation.prompt = "Warm bed"

        await startAndApprove(viewModel)

        #expect(
            viewModel.generation.phase
                == .failed("Generated media was added to the media pool but could not be placed on the timeline.")
        )
        viewModel.tearDown()
    }

    @Test func speechScriptSaveFailureIsPresentedButGenerationFinishes() async {
        let harness = TestHarness()
        harness.mediaLibrary.importedKind = .audio
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            speechProviders: [FixedSpeechProviderForGenerationTests()]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.generation.capability = .speech
        viewModel.generation.prompt = "Narration"
        harness.settingsRepository.saveError = GenerationEdgeFailure()

        await startAndApprove(viewModel)

        #expect(viewModel.generation.phase == .finished("generated-speech"))
        #expect(viewModel.errorMessage == "Generation edge failure")
        viewModel.tearDown()
    }
}
