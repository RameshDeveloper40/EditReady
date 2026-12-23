import AppKit
import Foundation
import SwiftUI
import Testing
@testable import EditReady

@MainActor
private struct StubLogExporter: LogExporting {
    func captureLogs(since date: Date) async throws -> String { "captured logs" }
}

private struct EditorViewTestFailure: LocalizedError {
    var errorDescription: String? { "Editor view test failure" }
}

@Suite("Editor view")
@MainActor
struct EditorViewTests {
    private func makeChatViewModel(editor: EditorViewModel) -> AgentChatViewModel {
        AgentChatViewModel(
            editor: editor,
            memoryStore: StubAgentMemoryStore(),
            defaults: UserDefaults(suiteName: "EditorViewTests.\(UUID().uuidString)")!,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )
    }

    private func makeEditorView(_ viewModel: EditorViewModel) -> EditorView {
        let bridgeDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditorViewTests-\(UUID().uuidString)", isDirectory: true)
        let bridge = AgentBridge(
            locations: AgentBridgeLocations(
                inbox: bridgeDirectory.appendingPathComponent("inbox", isDirectory: true),
                outbox: bridgeDirectory.appendingPathComponent("outbox", isDirectory: true),
                tokenFile: bridgeDirectory.appendingPathComponent("token")
            ),
            actions: viewModel
        )
        let configurationStore = InMemoryMCPConfigurationStore()
        try? configurationStore.saveConfiguration(MCPConfiguration(isEnabled: false, port: 0))
        let mcpService = MCPService(editor: viewModel, store: configurationStore)
        return EditorView(
            viewModel: viewModel,
            agentViewModel: makeChatViewModel(editor: viewModel),
            agentBridge: bridge,
            mcpService: mcpService,
            logExporting: StubLogExporter()
        )
    }

    private func renderEditor(_ viewModel: EditorViewModel) {
        ViewHost.hostInWindow(makeEditorView(viewModel), size: CGSize(width: 1600, height: 1000))
    }


    private func waitUntil(_ condition: @escaping () -> Bool) async {
        for _ in 0..<2000 where !condition() {
            await Task.yield()
        }
    }

    @Test func rendersEmptyProject() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        renderEditor(viewModel)

        #expect(viewModel.assets.isEmpty)
        #expect(viewModel.timeline.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersPopulatedProject() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 6, kind: .video)
        let audio = MediaAsset(name: "Score", duration: 4, kind: .audio)
        harness.mediaLibrary.assets = [video, audio]
        harness.thumbnailService.image = NSImage(size: NSSize(width: 44, height: 28))
        harness.waveformService.peaks = [0.2, 0.5, 0.9, 0.4]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.addAssetToTimeline(video)
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.addTitle(style: .lowerThird)
        viewModel.selectAsset(video)
        viewModel.seek(to: 1)
        viewModel.presentNotice("The export finished.")

        renderEditor(viewModel)

        #expect(viewModel.assets.count == 2)
        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.titles.count == 1)
        #expect(viewModel.activeTitle != nil)
        viewModel.tearDown()
    }

    @Test func rendersExportingAndFinishedStates() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 6, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)

        viewModel.setExportState(.exporting)
        renderEditor(viewModel)

        viewModel.setExportState(.finished(URL(fileURLWithPath: "/tmp/Edit.mp4")))
        renderEditor(viewModel)

        viewModel.setExportState(.failed("Export failed"))
        renderEditor(viewModel)

        #expect(viewModel.exportState == .failed("Export failed"))
        viewModel.tearDown()
    }

    @Test func rendersCaptionOverlayAtPlayhead() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 6, kind: .video)
        harness.mediaLibrary.assets = [video]
        harness.transcriptRepository.transcripts[video.id] = [
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.setCaptionsVisible(true)
        viewModel.seek(to: 0.5)

        renderEditor(viewModel)

        #expect(viewModel.currentCaption == "hello")
        viewModel.tearDown()
    }

    @Test func rendersErrorAlertState() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.present(EditorViewTestFailure())

        renderEditor(viewModel)

        #expect(viewModel.errorMessage == "Editor view test failure")
        viewModel.tearDown()
    }

    @Test func rendersPlayingTransportWithExportRangeAndTarget() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 6, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.seek(to: 1)
        await viewModel.markInAtPlayhead()
        viewModel.seek(to: 4)
        await viewModel.markOutAtPlayhead()
        viewModel.exportTargetMegabytes = 50
        viewModel.togglePlayback()
        #expect(viewModel.isPlaying)

        renderEditor(viewModel)

        #expect(viewModel.effectiveExportRange == TimeRange(start: 1, duration: 3))
        #expect(viewModel.exportTarget.label == "Max 50 MB")
        viewModel.tearDown()
    }

    @Test func rendersNoticeBannerThenDismissed() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.presentNotice("Export queued.")

        renderEditor(viewModel)

        #expect(viewModel.noticeMessage == "Export queued.")

        viewModel.clearNotice()
        renderEditor(viewModel)

        #expect(viewModel.noticeMessage == nil)
        viewModel.tearDown()
    }

    @Test func rendersFCPXMLImportConfirmationAndCancel() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let fcpxmlURL = URL(fileURLWithPath: "/tmp/Edit.fcpxml")
        viewModel.beginFCPXMLImport(from: fcpxmlURL)

        renderEditor(viewModel)

        #expect(viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == fcpxmlURL)

        viewModel.cancelFCPXMLImport()
        renderEditor(viewModel)

        #expect(!viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == nil)
        viewModel.tearDown()
    }

    @Test func rendersClipAudioAndTitleSelections() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 6, kind: .video)
        let audio = MediaAsset(name: "Score", duration: 4, kind: .audio)
        harness.mediaLibrary.assets = [video, audio]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        await viewModel.addAudioAssetToTimeline(audio)
        await viewModel.addTitle(style: .title)

        viewModel.selectClip(id: viewModel.timeline.clips[0].id)
        renderEditor(viewModel)
        #expect(viewModel.selectedClipIDs == [viewModel.timeline.clips[0].id])

        viewModel.selectAudioClip(id: viewModel.timeline.audioTracks[0][0].id)
        renderEditor(viewModel)
        #expect(viewModel.selectedAudioClipID == viewModel.timeline.audioTracks[0][0].id)
        #expect(viewModel.selectedClipIDs.isEmpty)

        viewModel.selectTitle(id: viewModel.timeline.titles[0].id)
        renderEditor(viewModel)
        #expect(viewModel.selectedTitleID == viewModel.timeline.titles[0].id)
        #expect(viewModel.selectedAudioClipID == nil)
        viewModel.tearDown()
    }




}
