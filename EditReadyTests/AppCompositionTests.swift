import SwiftData
import Testing
@testable import EditReady

@Suite("App composition")
@MainActor
struct AppCompositionTests {
    @Test func inMemoryCompositionUsesAnInMemoryStore() {
        let composition = AppComposition(inMemory: true)

        #expect(composition.modelContainer.configurations.first?.isStoredInMemoryOnly == true)
        #expect(composition.logExporting is OSLogExportService)
    }

    @Test func inMemoryCompositionLoadsAnEmptyProject() async {
        let composition = AppComposition(inMemory: true)

        await composition.editorViewModel.load()

        #expect(composition.editorViewModel.timeline.isEmpty)
        #expect(composition.editorViewModel.assets.isEmpty)
        composition.editorViewModel.tearDown()
    }
}
