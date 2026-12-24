import Foundation
import SwiftData

@Model
final class MediaAssetModel {
    var id: UUID
    var name: String
    var duration: Double
    var kind: String
    var frameRate: Double = 30
    var bookmark: Data

    init(id: UUID, name: String, duration: Double, kind: String, frameRate: Double, bookmark: Data) {
        self.id = id
        self.name = name
        self.duration = duration
        self.kind = kind
        self.frameRate = frameRate
        self.bookmark = bookmark
    }
}

@Model
final class TimelineClipModel {
    var id: UUID
    var assetID: UUID
    var sourceStart: Double
    var sourceDuration: Double
    var orderIndex: Int
    var speed: Double = 1
    var freezeFrameTime: Double?
    var exposure: Double = 0
    var contrast: Double = 1
    var saturation: Double = 1
    var temperature: Double = 0

    init(
        id: UUID,
        assetID: UUID,
        sourceStart: Double,
        sourceDuration: Double,
        orderIndex: Int,
        speed: Double = 1,
        freezeFrameTime: Double? = nil,
        exposure: Double = 0,
        contrast: Double = 1,
        saturation: Double = 1,
        temperature: Double = 0
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceStart = sourceStart
        self.sourceDuration = sourceDuration
        self.orderIndex = orderIndex
        self.speed = speed
        self.freezeFrameTime = freezeFrameTime
        self.exposure = exposure
        self.contrast = contrast
        self.saturation = saturation
        self.temperature = temperature
    }
}

@Model
final class TranscriptModel {
    var assetID: UUID
    var wordsData: Data

    init(assetID: UUID, wordsData: Data) {
        self.assetID = assetID
        self.wordsData = wordsData
    }
}

@Model
final class ProjectSettingsModel {
    var identifier: String
    var projectName: String
    var lastSpeechScript: String = ""
    var canvasWidth: Int = 1920
    var canvasHeight: Int = 1080
    var captionStylesData: Data = Data()
    var timelinesData: Data = Data()
    var activeTimelineID: UUID?
    var exportInPoint: Double?
    var exportOutPoint: Double?

    init(
        identifier: String,
        projectName: String,
        lastSpeechScript: String = "",
        canvasWidth: Int = 1920,
        canvasHeight: Int = 1080,
        captionStylesData: Data = Data(),
        timelinesData: Data = Data(),
        activeTimelineID: UUID? = nil,
        exportInPoint: Double? = nil,
        exportOutPoint: Double? = nil
    ) {
        self.identifier = identifier
        self.projectName = projectName
        self.lastSpeechScript = lastSpeechScript
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.captionStylesData = captionStylesData
        self.timelinesData = timelinesData
        self.activeTimelineID = activeTimelineID
        self.exportInPoint = exportInPoint
        self.exportOutPoint = exportOutPoint
    }
}

@Model
final class TimelineAudioTrackModel {
    var trackIndex: Int

    init(trackIndex: Int) {
        self.trackIndex = trackIndex
    }
}

@Model
final class TimelineTitleModel {
    var id: UUID
    var style: String
    var headline: String
    var subheadline: String
    var accentRed: Double
    var accentGreen: Double
    var accentBlue: Double
    var accentAlpha: Double
    var textRed: Double
    var textGreen: Double
    var textBlue: Double
    var textAlpha: Double
    var timelineStart: Double
    var duration: Double

    init(
        id: UUID,
        style: String,
        headline: String,
        subheadline: String,
        accentRed: Double,
        accentGreen: Double,
        accentBlue: Double,
        accentAlpha: Double,
        textRed: Double,
        textGreen: Double,
        textBlue: Double,
        textAlpha: Double,
        timelineStart: Double,
        duration: Double
    ) {
        self.id = id
        self.style = style
        self.headline = headline
        self.subheadline = subheadline
        self.accentRed = accentRed
        self.accentGreen = accentGreen
        self.accentBlue = accentBlue
        self.accentAlpha = accentAlpha
        self.textRed = textRed
        self.textGreen = textGreen
        self.textBlue = textBlue
        self.textAlpha = textAlpha
        self.timelineStart = timelineStart
        self.duration = duration
    }
}

@Model
final class TimelineAudioClipModel {
    var id: UUID
    var assetID: UUID
    var sourceStart: Double
    var sourceDuration: Double
    var timelineStart: Double
    var trackIndex: Int
    var orderIndex: Int

    init(
        id: UUID,
        assetID: UUID,
        sourceStart: Double,
        sourceDuration: Double,
        timelineStart: Double,
        trackIndex: Int,
        orderIndex: Int
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceStart = sourceStart
        self.sourceDuration = sourceDuration
        self.timelineStart = timelineStart
        self.trackIndex = trackIndex
        self.orderIndex = orderIndex
    }
}

@Model
final class TimelineOverlayClipModel {
    var id: UUID
    var assetID: UUID
    var sourceStart: Double
    var sourceDuration: Double
    var timelineStart: Double
    var exposure: Double = 0
    var contrast: Double = 1
    var saturation: Double = 1
    var temperature: Double = 0

    init(
        id: UUID,
        assetID: UUID,
        sourceStart: Double,
        sourceDuration: Double,
        timelineStart: Double,
        exposure: Double = 0,
        contrast: Double = 1,
        saturation: Double = 1,
        temperature: Double = 0
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceStart = sourceStart
        self.sourceDuration = sourceDuration
        self.timelineStart = timelineStart
        self.exposure = exposure
        self.contrast = contrast
        self.saturation = saturation
        self.temperature = temperature
    }
}

@Model
final class TimelineVersionModel {
    var id: UUID
    var name: String?
    var kind: String
    var timelineData: Data
    var createdAt: Date

    init(id: UUID, name: String?, kind: String, timelineData: Data, createdAt: Date) {
        self.id = id
        self.name = name
        self.kind = kind
        self.timelineData = timelineData
        self.createdAt = createdAt
    }
}
