import Foundation
import SwiftData

final class SwiftDataProjectSettingsRepository: ProjectSettingsRepository {
    private static let settingsIdentifier = "project-settings"

    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @MainActor
    func loadProjectName() async throws -> String? {
        let identifier = Self.settingsIdentifier
        let descriptor = FetchDescriptor<ProjectSettingsModel>(
            predicate: #Predicate { $0.identifier == identifier }
        )
        return try modelContext.fetch(descriptor).first.map { ProjectSettingsMapper.toDomain($0) }
    }

    @MainActor
    func saveProjectName(_ name: String) async throws {
        let identifier = Self.settingsIdentifier
        let descriptor = FetchDescriptor<ProjectSettingsModel>(
            predicate: #Predicate { $0.identifier == identifier }
        )
        let existingSettings = try modelContext.fetch(descriptor)
        if let settings = existingSettings.first {
            settings.projectName = name
            for duplicate in existingSettings.dropFirst() {
                modelContext.delete(duplicate)
            }
        } else {
            modelContext.insert(
                ProjectSettingsModel(identifier: Self.settingsIdentifier, projectName: name)
            )
        }
        try modelContext.save()
    }
}
