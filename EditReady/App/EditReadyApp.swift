import Foundation
import SwiftData
import SwiftUI

@main
struct EditReadyApp: App {
    private let composition = AppComposition(
        inMemory: ProcessInfo.processInfo.arguments.contains("-uiTesting")
    )

    var body: some Scene {
        WindowGroup {
            EditorView(
                viewModel: composition.editorViewModel,
                agentViewModel: composition.agentChatViewModel,
                agentBridge: composition.agentBridge
            )
        }
        .modelContainer(composition.modelContainer)
        .defaultSize(width: 1200, height: 760)
    }
}
