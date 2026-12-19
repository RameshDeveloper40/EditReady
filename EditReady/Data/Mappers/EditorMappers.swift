enum MediaAssetMapper {
    static func toDomain(_ model: MediaAssetModel) -> MediaAsset {
        MediaAsset(
            id: model.id,
            name: model.name,
            duration: model.duration,
            kind: MediaKind(rawValue: model.kind) ?? .video,
            frameRate: model.frameRate
        )
    }
}

enum TimelineClipMapper {
    static func toDomain(_ model: TimelineClipModel) -> TimelineClip {
        TimelineClip(
            id: model.id,
            assetID: model.assetID,
            sourceRange: TimeRange(start: model.sourceStart, duration: model.sourceDuration)
        )
    }

    static func toModel(_ clip: TimelineClip, orderIndex: Int) -> TimelineClipModel {
        TimelineClipModel(
            id: clip.id,
            assetID: clip.assetID,
            sourceStart: clip.sourceRange.start,
            sourceDuration: clip.sourceRange.duration,
            orderIndex: orderIndex
        )
    }
}

enum ProjectSettingsMapper {
    static func toDomain(_ model: ProjectSettingsModel) -> String {
        model.projectName
    }
}

enum TimelineAudioClipMapper {
    static func toDomain(_ model: TimelineAudioClipModel) -> TimelineAudioClip {
        TimelineAudioClip(
            id: model.id,
            assetID: model.assetID,
            sourceRange: TimeRange(start: model.sourceStart, duration: model.sourceDuration),
            timelineStart: model.timelineStart
        )
    }

    static func toModel(
        _ clip: TimelineAudioClip,
        trackIndex: Int,
        orderIndex: Int
    ) -> TimelineAudioClipModel {
        TimelineAudioClipModel(
            id: clip.id,
            assetID: clip.assetID,
            sourceStart: clip.sourceRange.start,
            sourceDuration: clip.sourceRange.duration,
            timelineStart: clip.timelineStart,
            trackIndex: trackIndex,
            orderIndex: orderIndex
        )
    }
}
