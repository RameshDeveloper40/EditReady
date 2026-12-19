import Foundation
import SwiftData

final class SwiftDataTimelineRepository: TimelineRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @MainActor
    func loadTimeline() async throws -> Timeline {
        let descriptor = FetchDescriptor<TimelineClipModel>(sortBy: [SortDescriptor(\.orderIndex)])
        return Timeline(clips: try modelContext.fetch(descriptor).map(TimelineClipMapper.toDomain))
    }

    @MainActor
    func save(_ timeline: Timeline) async throws {
        for model in try modelContext.fetch(FetchDescriptor<TimelineClipModel>()) {
            modelContext.delete(model)
        }
        for (index, clip) in timeline.clips.enumerated() {
            modelContext.insert(TimelineClipMapper.toModel(clip, orderIndex: index))
        }
        try modelContext.save()
    }
}
