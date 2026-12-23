import Foundation
import Testing
@testable import EditReady

@Suite("Agent command catalog")
struct AgentCommandCatalogTests {
    private let allCommands: [AgentCommand] = [
        .removeFillerWords, .splitAtPlayhead, .deleteSelectedClip,
        .moveSelectedClipLeft, .moveSelectedClipRight,
        .trimSelectedLeading(seconds: 2), .trimSelectedTrailing(seconds: 3),
        .undo, .redo, .showCaptions, .hideCaptions, .transcribeSelectedAsset,
        .inspectTimeline, .inspectMedia, .inspectTranscript,
        .seekPlayhead(seconds: 1), .splitAtTime(seconds: 2),
        .addTitle(text: "Title"), .selectClip(index: 1),
        .addClip(named: "Clip"), .addAudio(named: "Music"),
        .setTitleText(text: "New"), .setTitleColor(color: .red), .setTitleStyle(style: .lowerThird),
        .setClipExposure(value: 0.5), .setClipContrast(value: 1.2),
        .setClipSaturation(value: 0.8), .setClipTemperature(value: 25),
        .resetClipColor, .markIn, .markOut, .clearRange,
        .selectAudioClip(track: 1, index: 2), .moveSelectedAudioClip(seconds: -1.5),
        .trimSelectedAudioClip(edge: .trailing, seconds: 2),
        .createAudioTrack, .deleteAudioTrack(index: 2), .detectScenes,
        .matchColorToClip(index: 2), .cleanUpSpeech(kind: .pause, pacing: .natural),
        .selectMedia(index: 1), .removeMedia(named: "Old"), .deleteWord(text: "um")
    ]

    @Test func everyCommandHasAnMcpName() {
        let mcpNames = allCommands.map { AgentCommandCatalog.descriptor(for: $0).mcpName }

        #expect(mcpNames.allSatisfy { !$0.isEmpty })
        #expect(AgentCommandCatalog.descriptor(for: .trimSelectedLeading(seconds: 1)).mcpName == "trim_selected_clip")
        #expect(AgentCommandCatalog.descriptor(for: .cleanUpSpeech(kind: nil, pacing: .tight)).mcpName == "clean_up_speech")
    }

    @Test func commandsMapToTheirCategories() {
        #expect(AgentCommandCatalog.descriptor(for: .inspectTimeline).category == .inspection)
        #expect(AgentCommandCatalog.descriptor(for: .inspectMedia).category == .inspection)
        #expect(AgentCommandCatalog.descriptor(for: .inspectTranscript).category == .inspection)
        #expect(AgentCommandCatalog.descriptor(for: .showCaptions).category == .captions)
        #expect(AgentCommandCatalog.descriptor(for: .hideCaptions).category == .captions)
        #expect(AgentCommandCatalog.descriptor(for: .transcribeSelectedAsset).category == .transcription)
        #expect(AgentCommandCatalog.descriptor(for: .undo).category == .history)
        #expect(AgentCommandCatalog.descriptor(for: .redo).category == .history)
        #expect(AgentCommandCatalog.descriptor(for: .splitAtPlayhead).category == .editing)
        #expect(AgentCommandCatalog.descriptor(for: .deleteWord(text: "um")).category == .editing)
    }

    @Test func everyCategoryHasATitle() {
        for category in AgentActionCategory.allCases {
            #expect(!category.title.isEmpty)
        }
        #expect(AgentActionCategory.inspection.title == "Project Inspection")
        #expect(AgentActionCategory.history.title == "Undo and Redo")
    }

    @Test func everyCommandHasASummary() {
        for command in allCommands {
            #expect(!AgentCommandSummary.make(for: [command]).isEmpty)
        }
        let joined = AgentCommandSummary.make(for: allCommands)
        #expect(!joined.isEmpty)
    }

    @Test func summariesDescribeFormattedArguments() {
        #expect(AgentCommandSummary.make(for: [.trimSelectedLeading(seconds: 2)]) == "Trimmed 2.0s from the start.")
        #expect(AgentCommandSummary.make(for: [.setTitleStyle(style: .lowerThird)]) == "Changed the title style to Lower Third.")
        #expect(AgentCommandSummary.make(for: [.cleanUpSpeech(kind: nil, pacing: .tight)]) == "Cleaned up speech at tight pace.")
        #expect(AgentCommandSummary.make(for: [.selectAudioClip(track: 1, index: 2)]) == "Selected audio clip 2 on track 1.")
        #expect(AgentCommandSummary.make(for: [.undo, .redo]) == "Undid the last edit. Redid the edit.")
    }

    @Test func unsupportedRequestsAdvertiseCapabilities() {
        #expect(!AgentCapabilities.reply.isEmpty)
        #expect(UnsupportedAgentRequest().errorDescription == AgentCapabilities.reply)
    }
}
