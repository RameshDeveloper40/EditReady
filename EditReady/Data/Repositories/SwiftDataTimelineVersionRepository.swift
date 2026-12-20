import Foundation
import OSLog
import SwiftData

nonisolated enum TimelineVersionRepositoryError: LocalizedError {
    case unreadableTimeline(versionID: UUID, reason: String)

    var errorDescription: String? {
        switch self {
        case .unreadableTimeline(let versionID, let reason):
            return "Saved version \(versionID.uuidString) could not be read: \(reason)"
        }
    }
}

final class SwiftDataTimelineVersionRepository: TimelineVersionRepository {
    private let modelContext: ModelContext
    private let logger = Logger(subsystem: "EditReady", category: "Versions")

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @MainActor
    func loadVersions() async throws -> [TimelineVersion] {
        let descriptor = FetchDescriptor<TimelineVersionModel>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        var versions: [TimelineVersion] = []
        for model in try modelContext.fetch(descriptor) {
            do {
                versions.append(try Self.toDomain(model))
            } catch {
                logger.error(
                    "Skipping unreadable timeline version \(model.id.uuidString, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
        return versions
    }

    @MainActor
    func save(_ version: TimelineVersion) async throws {
        let timelineData = try JSONEncoder().encode(version.timeline)
        modelContext.insert(
            TimelineVersionModel(
                id: version.id,
                name: version.name,
                kind: version.kind.rawValue,
                timelineData: timelineData,
                createdAt: version.createdAt
            )
        )
        try modelContext.save()
    }

    @MainActor
    func delete(versionID: UUID) async throws {
        let descriptor = FetchDescriptor<TimelineVersionModel>(
            predicate: #Predicate { model in model.id == versionID }
        )
        for model in try modelContext.fetch(descriptor) {
            modelContext.delete(model)
        }
        try modelContext.save()
    }

    private static func toDomain(_ model: TimelineVersionModel) throws -> TimelineVersion {
        do {
            let timeline = try JSONDecoder().decode(Timeline.self, from: model.timelineData)
            return TimelineVersion(
                id: model.id,
                name: model.name,
                kind: TimelineVersionKind(rawValue: model.kind) ?? .automatic,
                timeline: timeline,
                createdAt: model.createdAt
            )
        } catch {
            throw TimelineVersionRepositoryError.unreadableTimeline(
                versionID: model.id,
                reason: error.localizedDescription
            )
        }
    }
}
