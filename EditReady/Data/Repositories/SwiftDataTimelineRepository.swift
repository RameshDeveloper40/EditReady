import Foundation
import SwiftData

final class SwiftDataTimelineRepository: TimelineRepository {
    private let modelContext: ModelContext
    var beforeSave: (() throws -> Void)?

    init(modelContext: ModelContext, beforeSave: (() throws -> Void)? = nil) {
        self.modelContext = modelContext
        self.beforeSave = beforeSave
    }

    private func settingsModel() throws -> ProjectSettingsModel {
        let descriptor = FetchDescriptor<ProjectSettingsModel>()
        let existing = try modelContext.fetch(descriptor).first
        if let existing { return existing }
        let model = ProjectSettingsModel(identifier: "default", projectName: RenameProjectUseCase.defaultName)
        modelContext.insert(model)
        return model
    }

    @MainActor
    func loadTimelines() async throws -> [Timeline] {
        let model = try settingsModel()
        guard !model.timelinesData.isEmpty else {
            return [Timeline()]
        }
        return try JSONDecoder().decode([Timeline].self, from: model.timelinesData)
    }

    @MainActor
    func saveTimelines(_ timelines: [Timeline]) async throws {
        do {
            try modelContext.transaction {
                let model = try settingsModel()
                model.timelinesData = try JSONEncoder().encode(timelines)
                try beforeSave?()
            }
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    @MainActor
    func saveActiveTimelineID(_ id: UUID) async throws {
        do {
            try modelContext.transaction {
                let model = try settingsModel()
                model.activeTimelineID = id
                try beforeSave?()
            }
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    @MainActor
    func loadActiveTimelineID() async throws -> UUID? {
        let descriptor = FetchDescriptor<ProjectSettingsModel>()
        return try modelContext.fetch(descriptor).first?.activeTimelineID
    }
}
