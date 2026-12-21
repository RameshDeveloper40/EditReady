import Foundation
import Synchronization
import Testing
@testable import EditReady

@MainActor
final class StubGenerationApprovalRepository: GenerationApprovalRepository {
    private(set) var stored: Set<GenerationCapability>
    private var failsSaving = false

    init(_ stored: Set<GenerationCapability> = []) {
        self.stored = stored
    }

    func setFailsSaving(_ fails: Bool) {
        failsSaving = fails
    }

    @MainActor
    func loadAutoAllowedCapabilities() async throws -> Set<GenerationCapability> {
        stored
    }

    @MainActor
    func saveAutoAllowedCapabilities(_ capabilities: Set<GenerationCapability>) async throws {
        if failsSaving { throw StubApprovalFailure() }
        stored = capabilities
    }
}

private struct StubApprovalFailure: LocalizedError, Sendable {
    var errorDescription: String? { "Approval store failed" }
}

private final class CountingSpeechProvider: SpeechGenerationProvider, Sendable {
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

@Suite("Generation approval policy")
struct GenerationApprovalPolicyTests {
    @Test func everythingAsksByDefault() {
        let policy = GenerationApprovalPolicy()

        for capability in GenerationCapability.allCases {
            #expect(policy.requiresApproval(for: capability))
        }
    }

    @Test func autoAllowAndRevokePerCapability() {
        var policy = GenerationApprovalPolicy()

        policy.setAutoAllowed(true, for: .speech)

        #expect(!policy.requiresApproval(for: .speech))
        #expect(policy.requiresApproval(for: .video))

        policy.setAutoAllowed(false, for: .speech)

        #expect(policy.requiresApproval(for: .speech))
    }

    @Test func userDefaultsRepositoryRoundTrips() async throws {
        let defaults = UserDefaults(suiteName: "GenerationApprovalTests-\(UUID().uuidString)") ?? .standard
        let repository = UserDefaultsGenerationApprovalRepository(defaults: defaults)

        try await repository.saveAutoAllowedCapabilities([.speech, .music])
        let loaded = try await repository.loadAutoAllowedCapabilities()

        #expect(loaded == [.speech, .music])
    }
}

@Suite("Generation approval flow")
@MainActor
struct GenerationApprovalFlowTests {
    private func waitForGenerationToFinish(_ viewModel: EditorViewModel) async {
        for _ in 0..<500 where viewModel.generationTask != nil {
            await Task.yield()
        }
    }

    private func makeConfiguredViewModel(
        harness: TestHarness,
        provider: CountingSpeechProvider
    ) async -> EditorViewModel {
        harness.mediaLibrary.importedKind = .audio
        harness.generationConfigurationStore.configuration = GenerationConfiguration(
            serviceName: "Agent",
            baseURL: "https://agent.example.com/generate"
        )
        harness.generationProviderFactory.registry = GenerationProviderRegistry(
            speechProviders: [provider]
        )
        let viewModel = harness.makeViewModel()
        await viewModel.prepareGeneration()
        viewModel.selectGenerationCapability(.speech)
        viewModel.generation.prompt = "Narration"
        return viewModel
    }

    @Test func firstGenerationAsksBeforeSubmitting() async {
        let harness = TestHarness()
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()

        #expect(viewModel.generation.pendingApproval?.capability == .speech)
        #expect(viewModel.generation.pendingApproval?.providerName == "stub-speech")
        #expect(provider.requests.isEmpty)
        #expect(viewModel.generation.phase == .idle)
        #expect(viewModel.generationTask == nil)
        viewModel.tearDown()
    }

    @Test func allowOnceRunsAndAsksAgainNextTime() async {
        let harness = TestHarness()
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: false)
        await waitForGenerationToFinish(viewModel)

        #expect(provider.requests.count == 1)
        #expect(viewModel.generation.pendingApproval == nil)

        viewModel.startGeneration()

        #expect(viewModel.generation.pendingApproval != nil)
        #expect(provider.requests.count == 1)
        viewModel.tearDown()
    }

    @Test func alwaysAllowPersistsAndSkipsTheCard() async {
        let harness = TestHarness()
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: true)
        await waitForGenerationToFinish(viewModel)

        #expect(provider.requests.count == 1)
        let stored = harness.generationApprovalRepository.stored
        #expect(stored == [.speech])

        viewModel.startGeneration()
        #expect(viewModel.generation.pendingApproval == nil)
        await waitForGenerationToFinish(viewModel)

        #expect(provider.requests.count == 2)
        viewModel.tearDown()
    }

    @Test func cancelNeverSubmits() async {
        let harness = TestHarness()
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()
        viewModel.cancelPendingGeneration()

        #expect(viewModel.generation.pendingApproval == nil)
        #expect(provider.requests.isEmpty)
        #expect(viewModel.generationTask == nil)
        viewModel.tearDown()
    }

    @Test func revokingAutoAllowAsksAgain() async {
        let harness = TestHarness()
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)
        await viewModel.setGenerationAutoAllowed(true, for: .speech)

        viewModel.startGeneration()
        await waitForGenerationToFinish(viewModel)
        #expect(provider.requests.count == 1)

        await viewModel.setGenerationAutoAllowed(false, for: .speech)
        viewModel.startGeneration()

        #expect(viewModel.generation.pendingApproval != nil)
        #expect(provider.requests.count == 1)
        viewModel.tearDown()
    }

    @Test func autoAllowLoadsFromRepository() async {
        let harness = TestHarness()
        try? await harness.generationApprovalRepository.saveAutoAllowedCapabilities([.speech])
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()
        await waitForGenerationToFinish(viewModel)

        #expect(viewModel.generation.pendingApproval == nil)
        #expect(provider.requests.count == 1)
        viewModel.tearDown()
    }

    @Test func approvalStoreFailureSurfacesAnError() async {
        let harness = TestHarness()
        harness.generationApprovalRepository.setFailsSaving(true)
        let provider = CountingSpeechProvider()
        let viewModel = await makeConfiguredViewModel(harness: harness, provider: provider)

        viewModel.startGeneration()
        await viewModel.approvePendingGeneration(allowAlways: true)
        await waitForGenerationToFinish(viewModel)

        #expect(viewModel.generation.errorMessage == "Approval store failed")
        #expect(provider.requests.count == 1)
        viewModel.tearDown()
    }
}
