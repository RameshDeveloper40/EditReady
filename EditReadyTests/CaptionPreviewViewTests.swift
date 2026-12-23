import SwiftUI
import Testing
@testable import EditReady

@Suite("Caption preview view")
@MainActor
struct CaptionPreviewViewTests {
    @Test(arguments: CaptionPosition.allCases)
    func rendersForEachPosition(position: CaptionPosition) {
        let cue = CaptionCue(text: "Hello there", range: TimeRange(start: 0, duration: 2))
        let style = CaptionStyle(preset: .classic, position: position)
        ViewHost.render(CaptionPreviewView(cue: cue, style: style))
    }

    @Test(arguments: CaptionStylePreset.allCases)
    func rendersForEachPreset(preset: CaptionStylePreset) {
        let cue = CaptionCue(text: "Animated caption", range: TimeRange(start: 0, duration: 2))
        ViewHost.render(CaptionPreviewView(cue: cue, style: CaptionStyle(preset: preset)))
    }
}
