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

    @MainActor
    func loadLastSpeechScript() async throws -> String? {
        let script = try settingsModel()?.lastSpeechScript ?? ""
        return script.isEmpty ? nil : script
    }

    @MainActor
    func saveLastSpeechScript(_ script: String) async throws {
        if let settings = try settingsModel() {
            settings.lastSpeechScript = script
        } else {
            modelContext.insert(
                ProjectSettingsModel(
                    identifier: Self.settingsIdentifier,
                    projectName: RenameProjectUseCase.defaultName,
                    lastSpeechScript: script
                )
            )
        }
        try modelContext.save()
    }

    @MainActor
    func loadCanvasSize() async throws -> CanvasSize? {
        try settingsModel().map { CanvasSize(width: $0.canvasWidth, height: $0.canvasHeight) }
    }

    @MainActor
    func saveCanvasSize(_ size: CanvasSize) async throws {
        if let settings = try settingsModel() {
            settings.canvasWidth = size.width
            settings.canvasHeight = size.height
        } else {
            modelContext.insert(
                ProjectSettingsModel(
                    identifier: Self.settingsIdentifier,
                    projectName: RenameProjectUseCase.defaultName,
                    canvasWidth: size.width,
                    canvasHeight: size.height
                )
            )
        }
        try modelContext.save()
    }

    private func settingsModel() throws -> ProjectSettingsModel? {
        let identifier = Self.settingsIdentifier
        let descriptor = FetchDescriptor<ProjectSettingsModel>(
            predicate: #Predicate { $0.identifier == identifier }
        )
        return try modelContext.fetch(descriptor).first
    }
}
