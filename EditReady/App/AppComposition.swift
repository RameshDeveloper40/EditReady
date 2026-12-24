import Foundation
import OSLog
import SwiftData

struct AppComposition {
    let modelContainer: ModelContainer
    let editorViewModel: EditorViewModel
    let agentChatViewModel: AgentChatViewModel
    let agentBridge: AgentBridge
    let mcpService: MCPService
    let logExporting: any LogExporting

    init(inMemory: Bool = false) {
        let container = Self.makeModelContainer(inMemory: inMemory)
        let mediaLibrary = SwiftDataMediaLibraryRepository(modelContext: container.mainContext)
        let timelineRepository = SwiftDataTimelineRepository(modelContext: container.mainContext)
        let timelineVersionRepository = SwiftDataTimelineVersionRepository(modelContext: container.mainContext)
        let transcriptRepository = SwiftDataTranscriptRepository(modelContext: container.mainContext)
        let settingsRepository = SwiftDataProjectSettingsRepository(modelContext: container.mainContext)
        let shortcutSettingsRepository = UserDefaultsShortcutSettingsRepository()
        let exportHistoryRepository = UserDefaultsExportHistoryRepository()
        let generationConfigurationStore: any GenerationConfigurationStore = inMemory
            ? InMemoryGenerationConfigurationStore()
            : LocalGenerationConfigurationStore()
        let agentModelConfigurationStore: any AgentModelConfigurationStore = inMemory
            ? InMemoryAgentModelConfigurationStore()
            : LocalAgentModelConfigurationStore()
        let editor = EditorViewModel(
            importMediaUseCase: ImportMediaUseCase(mediaLibrary: mediaLibrary),
            loadProjectUseCase: LoadProjectUseCase(
                mediaLibrary: mediaLibrary,
                timelineRepository: timelineRepository,
                settingsRepository: settingsRepository
            ),
            saveTimelineUseCase: SaveTimelineUseCase(timelineRepository: timelineRepository),
            removeMediaUseCase: RemoveMediaUseCase(mediaLibrary: mediaLibrary),
            resolveMediaURLUseCase: ResolveMediaURLUseCase(mediaLibrary: mediaLibrary),
            renameProjectUseCase: RenameProjectUseCase(settingsRepository: settingsRepository),
            saveCanvasUseCase: SaveCanvasUseCase(settingsRepository: settingsRepository),
            saveCaptionStylesUseCase: SaveCaptionStylesUseCase(settingsRepository: settingsRepository),
            projectSettingsRepository: settingsRepository,
            loadShortcutSettingsUseCase: LoadShortcutSettingsUseCase(repository: shortcutSettingsRepository),
            saveShortcutSettingsUseCase: SaveShortcutSettingsUseCase(repository: shortcutSettingsRepository),
            timelineVersionRepository: timelineVersionRepository,
            exportHistoryRepository: exportHistoryRepository,
            transcriptRepository: transcriptRepository,
            playbackService: AVTimelinePlaybackService(mediaLibrary: mediaLibrary),
            exportService: AVTimelineExportService(mediaLibrary: mediaLibrary),
            motionGraphicsExportService: ProResMotionGraphicsExportService(),
            transcriptionService: SpeechTranscriptionService(mediaLibrary: mediaLibrary),
            documentExportService: FileDocumentExportService(),
            thumbnailService: AVMediaThumbnailService(mediaLibrary: mediaLibrary),
            waveformService: AVWaveformService(mediaLibrary: mediaLibrary),
            generationConfigurationStore: generationConfigurationStore,
            generationProviderFactory: AgentGenerationProviderFactory(
                httpClient: URLSessionHTTPDataClient(),
                downloadDirectory: Self.generatedMediaDirectory()
            ),
            generationApprovalRepository: UserDefaultsGenerationApprovalRepository(),
            stillImageMaterializer: StillImageVideoWriter(outputDirectory: Self.generatedMediaDirectory()),
            sceneDetectionService: AVSceneDetectionService(mediaLibrary: mediaLibrary),
            frameColorStatisticsProvider: AVFrameColorStatisticsProvider(mediaLibrary: mediaLibrary),
            loadSpeechScriptUseCase: LoadSpeechScriptUseCase(settingsRepository: settingsRepository),
            saveSpeechScriptUseCase: SaveSpeechScriptUseCase(settingsRepository: settingsRepository)
        )
        modelContainer = container
        editorViewModel = editor
        agentChatViewModel = AgentChatViewModel(
            editor: editor,
            memoryStore: UserDefaultsAgentMemoryStore(),
            modelConfigurationStore: agentModelConfigurationStore,
            interpreterFactory: OpenAICompatibleInterpreterFactory(
                httpClient: URLSessionHTTPDataClient()
            ),
            linkFetcher: HTTPWebPageLinkFetcher(httpClient: URLSessionHTTPDataClient()),
            conversationStore: UserDefaultsAgentConversationStore()
        )
        agentBridge = AgentBridge(
            locations: .standard(applicationSupport: Self.applicationSupportDirectory()),
            actions: editor
        )
        mcpService = MCPService(
            editor: editor,
            store: inMemory ? InMemoryMCPConfigurationStore() : LocalMCPConfigurationStore()
        )
        logExporting = OSLogExportService()
    }

    private static func applicationSupportDirectory() -> URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
    }

    private static func generatedMediaDirectory() -> URL {
        let baseDirectory = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return baseDirectory.appendingPathComponent("EditReady/Generated Media", isDirectory: true)
    }

    private static func makeModelContainer(inMemory: Bool) -> ModelContainer {
        let schema = Schema([
            MediaAssetModel.self,
            TimelineClipModel.self,
            TimelineAudioClipModel.self,
            TimelineAudioTrackModel.self,
            TimelineTitleModel.self,
            TimelineOverlayClipModel.self,
            TimelineVersionModel.self,
            TranscriptModel.self,
            ProjectSettingsModel.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            Logger(subsystem: "EditReady", category: "Persistence")
                .error("Persistent store unavailable, using in-memory store: \(error.localizedDescription)")
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [fallback])
            } catch let fallbackError {
                fatalError("Could not create ModelContainer: \(fallbackError)")
            }
        }
    }
}
