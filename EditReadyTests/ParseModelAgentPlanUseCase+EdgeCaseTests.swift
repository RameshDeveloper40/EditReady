import Foundation
import Testing
@testable import EditReady

@Suite("Model agent plan parsing edge cases")
struct ParseModelAgentPlanEdgeCaseTests {
    private let parser = ParseModelAgentPlanUseCase()

    private func commands(_ json: String) throws -> [AgentCommand] {
        try parser.execute(json).commands
    }

    @Test func integerSecondsAreAccepted() throws {
        #expect(try commands(#"{"commands":[{"type":"seekPlayhead","seconds":5}]}"#) == [.seekPlayhead(seconds: 5)])
        #expect(try commands(#"{"commands":[{"type":"trimSelectedTrailing","seconds":2}]}"#) == [.trimSelectedTrailing(seconds: 2)])
        #expect(try commands(#"{"commands":[{"type":"moveSelectedAudioClip","seconds":-2}]}"#) == [.moveSelectedAudioClip(seconds: -2)])
    }

    @Test func stringSecondsAreRejected() {
        #expect(throws: InvalidAgentPlanError.missingTimeSeconds) {
            try parser.execute(#"{"commands":[{"type":"seekPlayhead","seconds":"5"}]}"#)
        }
    }

    @Test func doubleClipIndexIsTruncated() throws {
        #expect(try commands(#"{"commands":[{"type":"selectClip","index":2.9}]}"#) == [.selectClip(index: 2)])
    }

    @Test func missingClipIndexReportsZero() {
        #expect(throws: InvalidAgentPlanError.invalidClipIndex(0)) {
            try parser.execute(#"{"commands":[{"type":"selectClip"}]}"#)
        }
    }

    @Test func doubleTrackAndIndexAreAccepted() throws {
        #expect(
            try commands(#"{"commands":[{"type":"selectAudioClip","track":2.0,"index":1.0}]}"#)
                == [.selectAudioClip(track: 2, index: 1)]
        )
    }

    @Test func fractionalAudioTrackAndIndexAreTruncated() throws {
        #expect(
            try commands(#"{"commands":[{"type":"selectAudioClip","track":1.9,"index":2.2}]}"#)
                == [.selectAudioClip(track: 1, index: 2)]
        )
    }

    @Test func missingOffsetSecondsIsRejected() {
        #expect(throws: InvalidAgentPlanError.missingTimeSeconds) {
            try parser.execute(#"{"commands":[{"type":"moveSelectedAudioClip"}]}"#)
        }
    }

    @Test func colorValuesAcceptIntegersAndRangedDoubles() throws {
        #expect(try commands(#"{"commands":[{"type":"setClipExposure","value":1}]}"#) == [.setClipExposure(value: 1)])
        #expect(try commands(#"{"commands":[{"type":"setClipTemperature","value":-20}]}"#) == [.setClipTemperature(value: -20)])
        #expect(throws: InvalidAgentPlanError.outOfRangeColorValue(-3)) {
            try parser.execute(#"{"commands":[{"type":"setClipContrast","value":-3}]}"#)
        }
    }

    @Test func everyPositiveKeyRejectsZero() {
        for type in ["selectAudioClip", "deleteAudioTrack", "matchColorToClip", "selectMedia"] {
            #expect(throws: InvalidAgentPlanError.invalidNumber(type == "selectAudioClip" ? "track" : "index")) {
                try parser.execute(
                    #"{"commands":[{"type":"\#(type)","track":0,"index":0}]}"#
                )
            }
        }
    }

    @Test func cleanupKindHandlesAllAndCaseInsensitiveKinds() throws {
        #expect(try commands(#"{"commands":[{"type":"cleanUpSpeech","kind":"all"}]}"#) == [.cleanUpSpeech(kind: nil, pacing: .natural)])
        #expect(try commands(#"{"commands":[{"type":"cleanUpSpeech","kind":"RETAKE"}]}"#) == [.cleanUpSpeech(kind: .retake, pacing: .natural)])
    }

    @Test func pacingIsCaseInsensitiveAndValidated() throws {
        #expect(try commands(#"{"commands":[{"type":"cleanUpSpeech","pace":"Tight"}]}"#) == [.cleanUpSpeech(kind: nil, pacing: .tight)])
        #expect(throws: InvalidAgentPlanError.unknownPace("warp")) {
            try parser.execute(#"{"commands":[{"type":"cleanUpSpeech","pace":"warp"}]}"#)
        }
    }

    @Test func titleStyleIsCaseInsensitive() throws {
        #expect(
            try commands(#"{"commands":[{"type":"setTitleStyle","style":"LOWERTHIRD"}]}"#)
                == [.setTitleStyle(style: .lowerThird)]
        )
    }

    @Test func missingTitleColorIsReportedAsEmpty() {
        #expect(throws: InvalidAgentPlanError.unknownTitleColor("")) {
            try parser.execute(#"{"commands":[{"type":"setTitleColor"}]}"#)
        }
    }

    @Test func trimAudioWithoutEdgeReportsEmptyEdge() {
        #expect(throws: InvalidAgentPlanError.unknownEdge("")) {
            try parser.execute(#"{"commands":[{"type":"trimSelectedAudioClip","seconds":1}]}"#)
        }
    }

    @Test func trimAcceptsTheMaximum() throws {
        #expect(
            try commands(#"{"commands":[{"type":"trimSelectedLeading","seconds":30}]}"#)
                == [.trimSelectedLeading(seconds: 30)]
        )
    }

    @Test func blankReplyAloneIsAnEmptyPlan() {
        #expect(throws: InvalidAgentPlanError.emptyPlan) {
            try parser.execute(#"{"commands":[],"reply":"   "}"#)
        }
    }

    @Test func jsonIsExtractedFromSurroundingText() throws {
        #expect(
            try commands("Here is the plan: {\"commands\":[{\"type\":\"undo\"}]} Thanks!")
                == [.undo]
        )
    }

    @Test func malformedOrMissingJSONIsInvalidFormat() {
        #expect(throws: InvalidAgentPlanError.invalidFormat) {
            try parser.execute(#"{"commands": [}"#)
        }
        #expect(throws: InvalidAgentPlanError.invalidFormat) {
            try parser.execute("no json here")
        }
    }

    @Test func everyParseErrorHasADistinctDescription() {
        let errors: [InvalidAgentPlanError] = [
            .invalidFormat,
            .emptyPlan,
            .missingCommandType,
            .unknownCommand("explode"),
            .missingTrimSeconds,
            .unsafeTrimSeconds(31),
            .missingTimeSeconds,
            .unsafeTimeSeconds(-1),
            .missingTitleText,
            .invalidClipIndex(0),
            .missingMediaName,
            .unknownTitleColor("teal"),
            .unknownTitleStyle("cinematic"),
            .missingColorValue,
            .outOfRangeColorValue(3),
            .unknownEdge("middle"),
            .invalidNumber("track"),
            .unknownCleanupKind("noise"),
            .unknownPace("warp")
        ]

        let descriptions = errors.compactMap(\.errorDescription)

        #expect(descriptions.count == errors.count)
        #expect(Set(descriptions).count == errors.count)
    }
}
