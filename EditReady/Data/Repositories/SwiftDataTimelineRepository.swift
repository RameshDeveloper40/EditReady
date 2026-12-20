import Foundation
import SwiftData

final class SwiftDataTimelineRepository: TimelineRepository {
    private let modelContext: ModelContext
    var beforeSave: (() throws -> Void)?

    init(modelContext: ModelContext, beforeSave: (() throws -> Void)? = nil) {
        self.modelContext = modelContext
        self.beforeSave = beforeSave
    }

    @MainActor
    func loadTimeline() async throws -> Timeline {
        let clipDescriptor = FetchDescriptor<TimelineClipModel>(sortBy: [SortDescriptor(\.orderIndex)])
        let clips = try modelContext.fetch(clipDescriptor).map(TimelineClipMapper.toDomain)

        let trackDescriptor = FetchDescriptor<TimelineAudioTrackModel>(
            sortBy: [SortDescriptor(\.trackIndex)]
        )
        let trackModels = try modelContext.fetch(trackDescriptor)
        let audioDescriptor = FetchDescriptor<TimelineAudioClipModel>(
            sortBy: [SortDescriptor(\.trackIndex), SortDescriptor(\.orderIndex)]
        )
        let audioModels = try modelContext.fetch(audioDescriptor)
        let titleDescriptor = FetchDescriptor<TimelineTitleModel>(
            sortBy: [SortDescriptor(\.timelineStart)]
        )
        let titles = try modelContext.fetch(titleDescriptor).map(TimelineTitleMapper.toDomain)

        let highestTrackIndex = max(
            trackModels.map(\.trackIndex).max() ?? 0,
            audioModels.map(\.trackIndex).max() ?? 0
        )
        let trackCount = max(1, highestTrackIndex + 1)
        var audioTracks = [[TimelineAudioClip]](repeating: [], count: trackCount)
        for model in audioModels where model.trackIndex >= 0 && model.trackIndex < trackCount {
            audioTracks[model.trackIndex].append(TimelineAudioClipMapper.toDomain(model))
        }
        return Timeline(clips: clips, audioTracks: audioTracks, titles: titles)
    }

    @MainActor
    func save(_ timeline: Timeline) async throws {
        do {
            try saveInTransaction(timeline)
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func saveInTransaction(_ timeline: Timeline) throws {
        try modelContext.transaction {
            for model in try modelContext.fetch(FetchDescriptor<TimelineClipModel>()) {
                modelContext.delete(model)
            }
            for model in try modelContext.fetch(FetchDescriptor<TimelineAudioClipModel>()) {
                modelContext.delete(model)
            }
            for model in try modelContext.fetch(FetchDescriptor<TimelineAudioTrackModel>()) {
                modelContext.delete(model)
            }
            for model in try modelContext.fetch(FetchDescriptor<TimelineTitleModel>()) {
                modelContext.delete(model)
            }
            for title in timeline.titles {
                modelContext.insert(TimelineTitleMapper.toModel(title))
            }
            for (index, clip) in timeline.clips.enumerated() {
                modelContext.insert(TimelineClipMapper.toModel(clip, orderIndex: index))
            }
            for (trackIndex, trackClips) in timeline.audioTracks.enumerated() {
                modelContext.insert(TimelineAudioTrackModel(trackIndex: trackIndex))
                for (orderIndex, clip) in trackClips.enumerated() {
                    modelContext.insert(
                        TimelineAudioClipMapper.toModel(
                            clip,
                            trackIndex: trackIndex,
                            orderIndex: orderIndex
                        )
                    )
                }
            }
            try beforeSave?()
        }
    }
}
