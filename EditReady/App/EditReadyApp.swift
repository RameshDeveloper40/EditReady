import Foundation
import SwiftData
import SwiftUI

@main
struct EditReadyApp: App {
    @NSApplicationDelegateAdaptor(EditReadyAppDelegate.self) private var appDelegate

    private let composition = AppComposition(
        inMemory: ProcessInfo.processInfo.arguments.contains("-uiTesting")
    )

    var body: some Scene {
        WindowGroup {
            EditorView(
                viewModel: composition.editorViewModel,
                agentViewModel: composition.agentChatViewModel,
                agentBridge: composition.agentBridge,
                mcpService: composition.mcpService,
                logExporting: composition.logExporting
            )
        }
        .modelContainer(composition.modelContainer)
        .defaultSize(width: 1200, height: 760)
        .commands {
            EditorMenuCommands(editor: composition.editorViewModel)
        }
    }
}
