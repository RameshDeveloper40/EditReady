import Foundation
import SwiftUI
import Testing
@testable import EditReady

@MainActor
private final class SuspendingTranscriptionService: TranscriptionService {
    private var continuation: CheckedContinuation<[TranscriptWord], Error>?
    private(set) var startCount = 0

    func transcribe(assetID: UUID) async throws -> [TranscriptWord] {
        startCount += 1
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func finish(with words: [TranscriptWord]) {
        continuation?.resume(returning: words)
        continuation = nil
    }
}

@Suite("Transcript panel view")
@MainActor
struct TranscriptPanelViewTests {
    private func word(
        _ text: String,
        start: Double,
        duration: Double = 0.5,
        speaker: String? = nil
    ) -> TranscriptWord {
        TranscriptWord(
            text: text,
            sourceRange: TimeRange(start: start, duration: duration),
            speaker: speaker
        )
    }

    private func makeViewModel(
        _ harness: TestHarness,
        transcriptionService: any TranscriptionService
    ) -> EditorViewModel {
        EditorViewModel(
            importMediaUseCase: ImportMediaUseCase(mediaLibrary: harness.mediaLibrary),
            loadProjectUseCase: LoadProjectUseCase(
                mediaLibrary: harness.mediaLibrary,
                timelineRepository: harness.timelineRepository,
                settingsRepository: harness.settingsRepository
            ),
            saveTimelineUseCase: SaveTimelineUseCase(timelineRepository: harness.timelineRepository),
            removeMediaUseCase: RemoveMediaUseCase(mediaLibrary: harness.mediaLibrary),
            resolveMediaURLUseCase: ResolveMediaURLUseCase(mediaLibrary: harness.mediaLibrary),
            renameProjectUseCase: RenameProjectUseCase(settingsRepository: harness.settingsRepository),
            saveCanvasUseCase: SaveCanvasUseCase(settingsRepository: harness.settingsRepository),
            saveCaptionStylesUseCase: SaveCaptionStylesUseCase(settingsRepository: harness.settingsRepository),
            projectSettingsRepository: harness.settingsRepository,
            loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase(repository: harness.shortcutSettingsRepository),
            saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase(repository: harness.shortcutSettingsRepository),
            timelineVersionRepository: harness.timelineVersionRepository,
            exportHistoryRepository: harness.exportHistoryRepository,
            transcriptRepository: harness.transcriptRepository,
            playbackService: harness.playbackService,
            exportService: harness.exportService,
            motionGraphicsExportService: harness.motionGraphicsExportService,
            transcriptionService: transcriptionService,
            documentExportService: harness.documentExportService,
            thumbnailService: harness.thumbnailService,
            waveformService: harness.waveformService,
            generationConfigurationStore: harness.generationConfigurationStore,
            generationProviderFactory: harness.generationProviderFactory,
            generationApprovalRepository: harness.generationApprovalRepository,
            stillImageMaterializer: harness.stillImageMaterializer,
            sceneDetectionService: harness.sceneDetectionService,
            frameColorStatisticsProvider: harness.frameColorStatisticsProvider,
            loadSpeechScriptUseCase: LoadSpeechScriptUseCase(settingsRepository: harness.settingsRepository),
            saveSpeechScriptUseCase: SaveSpeechScriptUseCase(settingsRepository: harness.settingsRepository)
        )
    }

    @Test func rendersEmptyStateWithAndWithoutSelection() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))
        #expect(viewModel.transcriptWords.isEmpty)
        #expect(viewModel.selectedAssetID == nil)

        viewModel.selectAsset(asset)

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))
        #expect(viewModel.selectedAssetID == asset.id)
        #expect(viewModel.transcriptWords.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersLoadedTranscriptWithPausesSpeakersAndCaptions() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Interview", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptionService.words = [
            word("hello", start: 0.5, speaker: "Speaker 1"),
            word("there", start: 2.5, speaker: "Speaker 1"),
            word("friend", start: 4, speaker: "Speaker 2")
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        viewModel.toggleCaptions()

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))

        #expect(viewModel.transcriptAssetName == "Interview")
        #expect(viewModel.transcriptWords.count == 3)
        #expect(viewModel.speakerRuns.count == 2)
        #expect(viewModel.speakerRuns.first?.speaker == "Speaker 1")
        #expect(viewModel.transcriptPauses.count == 2)
        #expect(viewModel.pause(beforeWordID: viewModel.transcriptWords[1].id) != nil)
        #expect(viewModel.canRemovePause(viewModel.transcriptPauses[0]))
        #expect(viewModel.canSeek(toWordID: viewModel.transcriptWords[0].id))
        #expect(viewModel.isShowingCaptions)
        #expect(!viewModel.captionCues.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersTranscriptWithoutTimelineClip() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            word("one", start: 0),
            word("two", start: 2)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))

        #expect(viewModel.speakerRuns.first?.speaker == nil)
        #expect(!viewModel.transcriptPauses.isEmpty)
        #expect(!viewModel.canSeek(toWordID: viewModel.transcriptWords[0].id))
        #expect(!viewModel.canRemovePause(viewModel.transcriptPauses[0]))
        viewModel.tearDown()
    }

    @Test func rendersEmptyStateWhenTranscriptIsLoadedButNotTargeted() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptRepository.transcripts = [asset.id: [word("stored", start: 0)]]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))
        #expect(viewModel.transcripts.count == 1)
        #expect(viewModel.transcriptWords.isEmpty)
        #expect(viewModel.transcriptAssetName == "Transcript")

        viewModel.selectAsset(asset)

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))
        #expect(viewModel.transcriptWords.count == 1)
        #expect(viewModel.transcriptAssetName == "Clip")
        viewModel.tearDown()
    }

    @Test func rendersCaptionsToggledOnWithoutTranscript() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.toggleCaptions()

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))

        #expect(viewModel.isShowingCaptions)
        #expect(viewModel.captionCues.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersRepeatedPauseChips() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 12, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.transcriptionService.words = [
            word("one", start: 0),
            word("two", start: 2),
            word("three", start: 4),
            word("four", start: 6)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)

        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))

        #expect(viewModel.speakerRuns.count == 1)
        #expect(viewModel.transcriptPauses.count == 3)
        viewModel.tearDown()
    }

    @Test func rendersTranscribingSpinner() async {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        let transcriptionService = SuspendingTranscriptionService()
        let viewModel = makeViewModel(harness, transcriptionService: transcriptionService)
        await viewModel.load()
        viewModel.selectAsset(asset)

        let transcriptionTask = Task { await viewModel.transcribe(asset) }
        for _ in 0..<1000 where !viewModel.isTranscribing {
            await Task.yield()
        }
        guard viewModel.isTranscribing else {
            transcriptionTask.cancel()
            Issue.record("The transcription never started.")
            viewModel.tearDown()
            return
        }

        #expect(viewModel.transcriptWords.isEmpty)
        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))

        transcriptionService.finish(with: [word("hello", start: 0)])
        let outcome = await transcriptionTask.value

        #expect(outcome == .performed)
        #expect(!viewModel.isTranscribing)
        #expect(viewModel.transcriptWords.map(\.text) == ["hello"])
        ViewHost.render(TranscriptPanelView(viewModel: viewModel, onAttachToAgent: { _ in }))
        viewModel.tearDown()
    }
}
