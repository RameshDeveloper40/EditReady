import Foundation
import SwiftData

final class SwiftDataTimelineRepository: TimelineRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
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

        let highestTrackIndex = max(
            trackModels.map(\.trackIndex).max() ?? 0,
            audioModels.map(\.trackIndex).max() ?? 0
        )
        let trackCount = max(1, highestTrackIndex + 1)
        var audioTracks = [[TimelineAudioClip]](repeating: [], count: trackCount)
        for model in audioModels where model.trackIndex >= 0 && model.trackIndex < trackCount {
            audioTracks[model.trackIndex].append(TimelineAudioClipMapper.toDomain(model))
        }
        return Timeline(clips: clips, audioTracks: audioTracks)
    }

    @MainActor
    func save(_ timeline: Timeline) async throws {
        for model in try modelContext.fetch(FetchDescriptor<TimelineClipModel>()) {
            modelContext.delete(model)
        }
        for model in try modelContext.fetch(FetchDescriptor<TimelineAudioClipModel>()) {
            modelContext.delete(model)
        }
        for model in try modelContext.fetch(FetchDescriptor<TimelineAudioTrackModel>()) {
            modelContext.delete(model)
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
        try modelContext.save()
    }
}
