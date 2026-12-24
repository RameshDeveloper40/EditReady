import Foundation
import Testing
@testable import EditReady

@Suite("Project inspection descriptions")
struct ProjectInspectionDescriptionTests {
    @Test func timelineSummaryCountsClipsTitlesAndCaptions() {
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 2, duration: 3))
            ],
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 0, duration: 1)]
        )
        let captions = [
            CaptionCue(text: "hello", range: TimeRange(start: 0, duration: 1)),
            CaptionCue(text: "world", range: TimeRange(start: 1, duration: 1))
        ]

        let summary = DescribeTimelineUseCase().execute(timeline: timeline, captions: captions)

        #expect(summary == "Timeline: 2 video clips, 5.0s, 1 title, 2 caption cues.")
    }

    @Test func emptyTimelineSaysSo() {
        let summary = DescribeTimelineUseCase().execute(timeline: Timeline(), captions: [])

        #expect(summary == "The timeline is empty. Add media to start editing.")
    }

    @Test func mediaSummaryListsAssets() {
        let assets = [
            MediaAsset(name: "take-01", duration: 8, kind: .video),
            MediaAsset(name: "music", duration: 30, kind: .audio)
        ]

        let summary = DescribeMediaUseCase().execute(assets: assets)

        #expect(summary == "Media pool: 2 items. take-01 (video, 8.0s), music (audio, 30.0s).")
    }

    @Test func mediaSummaryTruncatesLongPools() {
        let assets = (1...10).map { MediaAsset(name: "clip-\($0)", duration: 1, kind: .video) }

        let summary = DescribeMediaUseCase().execute(assets: assets)

        #expect(summary.contains("Media pool: 10 items. clip-1"))
        #expect(summary.contains("and 2 more."))
    }

    @Test func emptyMediaPoolSaysSo() {
        #expect(DescribeMediaUseCase().execute(assets: []) == "The media pool is empty.")
    }

    @Test func transcriptSummaryNamesAssetsAndSpeakers() {
        let assetID = UUID()
        let transcripts: [UUID: [TranscriptWord]] = [
            assetID: [
                TranscriptWord(text: "hello", sourceRange: TimeRange(start: 0, duration: 1), speaker: "A"),
                TranscriptWord(text: "world", sourceRange: TimeRange(start: 1, duration: 1), speaker: "B")
            ]
        ]

        let summary = DescribeTranscriptUseCase().execute(
            transcripts: transcripts,
            assets: [MediaAsset(id: assetID, name: "take-01", duration: 2, kind: .video)]
        )

        #expect(summary == "Transcript: 2 words across 1 media item. take-01: 2 words. Speakers: A, B.")
    }

    @Test func transcriptSummaryWithoutTranscriptSaysSo() {
        let summary = DescribeTranscriptUseCase().execute(transcripts: [:], assets: [])

        #expect(summary == "No transcript yet. Transcribe media first.")
    }
}

@Suite("Project-aware agent tools")
@MainActor
struct ProjectAwareAgentTests {
    @Test func parserUnderstandsReadRequests() throws {
        let useCase = InterpretAgentCommandUseCase()

        #expect(try useCase.execute(prompt: "What's on the timeline?").commands == [.inspectTimeline])
        #expect(try useCase.execute(prompt: "List media").commands == [.inspectMedia])
        #expect(try useCase.execute(prompt: "Read the transcript").commands == [.inspectTranscript])
        #expect(try useCase.execute(prompt: "How long is the timeline").commands == [.inspectTimeline])
    }

    @Test func parserKeepsEditRequestsSeparateFromReads() throws {
        let commands = try InterpretAgentCommandUseCase()
            .execute(prompt: "Delete the selected clip").commands

        #expect(commands == [.deleteSelectedClip])
    }

    @Test func readCommandsRunWithoutMutatingTheTimeline() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 4, kind: .video)]
        harness.timelineRepository.timelines = [
            Timeline(
                clips: [TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 4))]
            )
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let before = viewModel.timeline

        let outcome = await viewModel.perform(.inspectTimeline)

        guard case .answered(let text) = outcome else {
            Issue.record("Expected an answered outcome, got \(outcome)")
            return
        }
        #expect(text.contains("1 video clip"))
        #expect(viewModel.timeline == before)
        #expect(harness.timelineRepository.saveCount == 0)
        viewModel.tearDown()
    }

    @Test func chatShowsReadToolCallAndAnswer() async {
        let harness = TestHarness()
        harness.mediaLibrary.assets = [MediaAsset(name: "Clip", duration: 4, kind: .video)]
        harness.timelineRepository.timelines = [
            Timeline(
                clips: [TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 4))]
            )
        ]
        let editor = harness.makeViewModel()
        await editor.load()
        let before = editor.timeline
        let chat = makeChat(editor: editor)

        await chat.send("What's on the timeline?")

        #expect(chat.messages.last?.text.contains("inspectTimeline: Timeline: 1 video clip") == true)
        #expect(editor.timeline == before)
        editor.tearDown()
    }

    @Test func readsNeverWaitForApproval() async {
        let harness = TestHarness()
        let editor = harness.makeViewModel()
        let chat = makeChat(editor: editor)
        chat.settings.autoAllowCategories = []

        await chat.send("What's on the timeline?")

        #expect(chat.pendingPlan == nil)
        #expect(chat.messages.last?.text.contains("inspectTimeline:") == true)
        editor.tearDown()
    }

    @Test func modelPlanParserAcceptsReadCommands() throws {
        let plan = try ParseModelAgentPlanUseCase().execute(
            #"{"commands": [{"type": "inspectMedia"}, {"type": "inspectTranscript"}]}"#
        )

        #expect(plan.commands == [.inspectMedia, .inspectTranscript])
    }

    private func makeChat(editor: EditorViewModel) -> AgentChatViewModel {
        AgentChatViewModel(
            editor: editor,
            memoryStore: StubAgentMemoryStore(),
            defaults: makeDefaults(),
            modelConfigurationStore: StubAgentModelConfigurationStore(),
            interpreterFactory: StubAgentInterpreterFactory()
        )
    }

    private func makeDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: "ProjectAwareAgentTests-\(UUID().uuidString)") ?? .standard
        defaults.removePersistentDomain(forName: "ProjectAwareAgentTests")
        return defaults
    }
}
