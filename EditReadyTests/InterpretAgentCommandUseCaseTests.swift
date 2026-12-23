import Foundation
import Testing
@testable import EditReady

@Suite("Agent command interpretation edge cases")
struct InterpretAgentCommandEdgeCaseTests {
    private let interpreter = InterpretAgentCommandUseCase()

    @Test func slowKeywordsSelectRelaxedPacing() throws {
        #expect(
            try interpreter.execute(prompt: "clean up pauses, slow pace").commands
                == [.cleanUpSpeech(kind: .pause, pacing: .relaxed)]
        )
    }

    @Test func retakesWinOverPauses() throws {
        #expect(
            try interpreter.execute(prompt: "clean up retakes and pauses").commands
                == [.cleanUpSpeech(kind: .retake, pacing: .natural)]
        )
    }

    @Test func trimClauseStopsAtAComma() throws {
        #expect(
            try interpreter.execute(prompt: "trim 2 seconds, then split").commands
                == [.splitAtPlayhead, .trimSelectedTrailing(seconds: 2)]
        )
    }

    @Test func trimWithoutANumberAddsNoCommand() {
        #expect(throws: UnsupportedAgentRequest.self) {
            try interpreter.execute(prompt: "trim the clip")
        }
    }

    @Test func mediaInspectionNeedsAReadVerb() throws {
        #expect(throws: UnsupportedAgentRequest.self) {
            try interpreter.execute(prompt: "media")
        }
        #expect(try interpreter.execute(prompt: "show the media").commands == [.inspectMedia])
    }

    @Test func deleteNeedsAClipOrSelection() throws {
        #expect(throws: UnsupportedAgentRequest.self) {
            try interpreter.execute(prompt: "delete")
        }
        #expect(try interpreter.execute(prompt: "delete the selection").commands == [.deleteSelectedClip])
    }

    @Test func captionsOffHidesCaptions() throws {
        #expect(try interpreter.execute(prompt: "captions off").commands == [.hideCaptions])
    }
}
