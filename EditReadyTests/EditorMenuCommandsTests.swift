import SwiftUI
import Testing
@testable import EditReady

@Suite("Editor menu commands")
@MainActor
struct EditorMenuCommandsTests {
    @Test func commandsHoldTheEditorAndBuildTheirBody() {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        let commands = EditorMenuCommands(editor: viewModel)

        let body = commands.body

        #expect(commands.editor === viewModel)
        _ = body
    }
}
