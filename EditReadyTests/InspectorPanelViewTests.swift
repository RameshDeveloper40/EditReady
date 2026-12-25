import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Inspector panel view")
@MainActor
struct InspectorPanelViewTests {
    private func makeChatViewModel(editor: EditorViewModel) -> AgentChatViewModel {
        AgentChatViewModel(
            editor: editor,
            memoryStore: StubAgentMemoryStore(),
            defaults: UserDefaults(suiteName: "InspectorPanelViewTests.\(UUID().uuidString)")!,
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )
    }

    private func render(
        mode: InspectorMode,
        editor: EditorViewModel,
        chat: AgentChatViewModel? = nil
    ) {
        ViewHost.render(
            InspectorPanelView(
                editorViewModel: editor,
                chatViewModel: chat ?? makeChatViewModel(editor: editor),
                mode: .constant(mode)
            ),
            size: CGSize(width: 380, height: 900)
        )
    }

    @Test func rendersEveryModeWithAnEmptyProject() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        for mode in InspectorMode.allCases {
            render(mode: mode, editor: viewModel)
        }

        #expect(InspectorMode.allCases.count == 6)
        viewModel.tearDown()
    }

    @Test func rendersSpeedWithSelectedClip() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        render(mode: .speed, editor: viewModel)

        #expect(viewModel.selectedClipID == viewModel.timeline.clips[0].id)
        viewModel.tearDown()
    }

    @Test func rendersTranscriptWithWordsPausesAndSpeakers() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.setTranscriptWords(
            [
                TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1), speaker: "Host"),
                TranscriptWord(text: "world", sourceRange: TimeRange(start: 3, duration: 1))
            ],
            for: video.id
        )
        viewModel.selectAsset(video)

        render(mode: .transcript, editor: viewModel)

        #expect(viewModel.transcriptWords.count == 2)
        #expect(viewModel.speakerRuns.count == 2)
        #expect(viewModel.transcriptPauses.count == 1)
        viewModel.tearDown()
    }

    @Test func rendersGraphicsWithSelectedTitle() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addTitle(style: .lowerThird)

        render(mode: .graphics, editor: viewModel)

        #expect(viewModel.selectedTitle != nil)
        viewModel.tearDown()
    }

    @Test func rendersColorWithSelectedClip() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        render(mode: .color, editor: viewModel)

        #expect(viewModel.selectedClipID == viewModel.timeline.clips[0].id)
        viewModel.tearDown()
    }

    @Test func rendersAudioWithDuckedClip() async {
        let harness = TestHarness()
        let video = MediaAsset(name: "Interview", duration: 4, kind: .video)
        harness.mediaLibrary.assets = [video]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(video)
        let audioClip = TimelineAudioClip(
            assetID: video.id,
            sourceRange: TimeRange(start: 0, duration: 4),
            timelineStart: 0,
            ducking: .default
        )
        viewModel.editTimeline { $0.appendAudioClip(audioClip, trackIndex: 0) }
        viewModel.selectAudioClip(id: audioClip.id)

        render(mode: .audio, editor: viewModel)

        #expect(viewModel.selectedAudioClipID == audioClip.id)
        viewModel.tearDown()
    }

    @Test func rendersChatWithPendingPlan() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let chat = makeChatViewModel(editor: viewModel)
        chat.settings.autoApplyEdits = false
        await chat.send("undo")

        render(mode: .chat, editor: viewModel, chat: chat)

        #expect(chat.pendingPlan != nil)
        viewModel.tearDown()
    }

}
