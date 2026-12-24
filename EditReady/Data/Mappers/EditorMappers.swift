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
            sourceRange: TimeRange(start: model.sourceStart, duration: model.sourceDuration),
            speed: model.speed,
            freezeFrameTime: model.freezeFrameTime,
            colorCorrection: ColorCorrection(
                exposure: model.exposure,
                contrast: model.contrast,
                saturation: model.saturation,
                temperature: model.temperature
            )
        )
    }

    static func toModel(_ clip: TimelineClip, orderIndex: Int) -> TimelineClipModel {
        TimelineClipModel(
            id: clip.id,
            assetID: clip.assetID,
            sourceStart: clip.sourceRange.start,
            sourceDuration: clip.sourceRange.duration,
            orderIndex: orderIndex,
            speed: clip.speed,
            freezeFrameTime: clip.freezeFrameTime,
            exposure: clip.colorCorrection.exposure,
            contrast: clip.colorCorrection.contrast,
            saturation: clip.colorCorrection.saturation,
            temperature: clip.colorCorrection.temperature
        )
    }
}

enum TimelineTitleMapper {
    static func toDomain(_ model: TimelineTitleModel) -> MotionGraphicsTemplate {
        MotionGraphicsTemplate(
            id: model.id,
            style: MotionGraphicsStyle(rawValue: model.style) ?? .lowerThird,
            headline: model.headline,
            subheadline: model.subheadline,
            accentColor: RGBAColor(
                red: model.accentRed,
                green: model.accentGreen,
                blue: model.accentBlue,
                alpha: model.accentAlpha
            ),
            textColor: RGBAColor(
                red: model.textRed,
                green: model.textGreen,
                blue: model.textBlue,
                alpha: model.textAlpha
            ),
            timelineStart: model.timelineStart,
            duration: model.duration
        )
    }

    static func toModel(_ title: MotionGraphicsTemplate) -> TimelineTitleModel {
        TimelineTitleModel(
            id: title.id,
            style: title.style.rawValue,
            headline: title.headline,
            subheadline: title.subheadline,
            accentRed: title.accentColor.red,
            accentGreen: title.accentColor.green,
            accentBlue: title.accentColor.blue,
            accentAlpha: title.accentColor.alpha,
            textRed: title.textColor.red,
            textGreen: title.textColor.green,
            textBlue: title.textColor.blue,
            textAlpha: title.textColor.alpha,
            timelineStart: title.timelineStart,
            duration: title.duration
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

enum TimelineOverlayClipMapper {
    static func toDomain(_ model: TimelineOverlayClipModel) -> TimelineOverlayClip {
        TimelineOverlayClip(
            id: model.id,
            assetID: model.assetID,
            sourceRange: TimeRange(start: model.sourceStart, duration: model.sourceDuration),
            timelineStart: model.timelineStart,
            colorCorrection: ColorCorrection(
                exposure: model.exposure,
                contrast: model.contrast,
                saturation: model.saturation,
                temperature: model.temperature
            )
        )
    }

    static func toModel(_ clip: TimelineOverlayClip) -> TimelineOverlayClipModel {
        TimelineOverlayClipModel(
            id: clip.id,
            assetID: clip.assetID,
            sourceStart: clip.sourceRange.start,
            sourceDuration: clip.sourceRange.duration,
            timelineStart: clip.timelineStart,
            exposure: clip.colorCorrection.exposure,
            contrast: clip.colorCorrection.contrast,
            saturation: clip.colorCorrection.saturation,
            temperature: clip.colorCorrection.temperature
        )
    }
}
