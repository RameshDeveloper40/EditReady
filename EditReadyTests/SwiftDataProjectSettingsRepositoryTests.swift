import Foundation
import SwiftData
import Testing
@testable import EditReady

@Suite("SwiftData project settings repository")
@MainActor
struct SwiftDataProjectSettingsRepositoryTests {
    private func makeRepository() throws -> (repository: SwiftDataProjectSettingsRepository, container: ModelContainer) {
        let container = try ModelContainer(
            for: ProjectSettingsModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return (SwiftDataProjectSettingsRepository(modelContext: container.mainContext), container)
    }

    @Test func freshStoreLoadsNothing() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        #expect(try await repository.loadProjectName() == nil)
        #expect(try await repository.loadLastSpeechScript() == nil)
        #expect(try await repository.loadCanvasSize() == nil)
        #expect(try await repository.loadCaptionStyles() == nil)
        #expect(try await repository.loadExportRangeMarkers() == nil)
    }

    @Test func savingProjectNameRemovesDuplicateSettingsRows() async throws {
        let (repository, container) = try makeRepository()
        container.mainContext.insert(ProjectSettingsModel(identifier: "project-settings", projectName: "First"))
        container.mainContext.insert(ProjectSettingsModel(identifier: "project-settings", projectName: "Second"))
        container.mainContext.insert(ProjectSettingsModel(identifier: "other", projectName: "Kept"))

        try await repository.saveProjectName("Final")

        #expect(try await repository.loadProjectName() == "Final")
        let descriptor = FetchDescriptor<ProjectSettingsModel>(
            predicate: #Predicate { $0.identifier == "project-settings" }
        )
        let remaining = try container.mainContext.fetch(descriptor)
        #expect(remaining.count == 1)
        #expect(remaining.first?.projectName == "Final")
    }

    @Test func speechScriptRoundTripsAndEmptyScriptLoadsAsNil() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.saveLastSpeechScript("Narration text")
        #expect(try await repository.loadLastSpeechScript() == "Narration text")

        try await repository.saveLastSpeechScript("")
        #expect(try await repository.loadLastSpeechScript() == nil)
    }

    @Test func exportRangeMarkersRoundTrip() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.saveExportRangeMarkers(ExportRangeMarkers(inPoint: 1, outPoint: 3))
        #expect(
            try await repository.loadExportRangeMarkers()
                == ExportRangeMarkers(inPoint: 1, outPoint: 3)
        )

        try await repository.saveExportRangeMarkers(ExportRangeMarkers(inPoint: nil, outPoint: nil))
        #expect(try await repository.loadExportRangeMarkers() == nil)
    }

    @Test func firstSaveCreatesTheRowWithDefaultProjectName() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.saveCanvasSize(CanvasSize(width: 1080, height: 1080))

        #expect(try await repository.loadProjectName() == RenameProjectUseCase.defaultName)
        #expect(try await repository.loadCanvasSize() == CanvasSize(width: 1080, height: 1080))
    }

    @Test func laterSavesKeepExistingValues() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.saveProjectName("My Film")
        try await repository.saveCanvasSize(CanvasSize(width: 1080, height: 1920))
        try await repository.saveLastSpeechScript("Script")
        try await repository.saveExportRangeMarkers(ExportRangeMarkers(inPoint: 2, outPoint: 5))

        #expect(try await repository.loadProjectName() == "My Film")
        #expect(try await repository.loadCanvasSize() == CanvasSize(width: 1080, height: 1920))
        #expect(try await repository.loadLastSpeechScript() == "Script")
        #expect(
            try await repository.loadExportRangeMarkers()
                == ExportRangeMarkers(inPoint: 2, outPoint: 5)
        )
    }

    @Test func captionStylesSaveCreatesTheRowOnAFreshStore() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }
        let settings = CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .bold, position: .top))

        try await repository.saveCaptionStyles(settings)

        #expect(try await repository.loadCaptionStyles() == settings)
        #expect(try await repository.loadProjectName() == RenameProjectUseCase.defaultName)
    }

    @Test func emptyCaptionStyleDataLoadsAsNil() async throws {
        let (repository, container) = try makeRepository()
        container.mainContext.insert(
            ProjectSettingsModel(identifier: "project-settings", projectName: "P")
        )

        #expect(try await repository.loadCaptionStyles() == nil)
    }

    @Test func exportRangeMarkersSaveCreatesTheRowOnAFreshStore() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.saveExportRangeMarkers(ExportRangeMarkers(inPoint: 4, outPoint: 9))

        #expect(
            try await repository.loadExportRangeMarkers()
                == ExportRangeMarkers(inPoint: 4, outPoint: 9)
        )
        #expect(try await repository.loadProjectName() == RenameProjectUseCase.defaultName)
    }
}
