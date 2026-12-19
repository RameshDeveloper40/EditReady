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

    init(id: UUID, assetID: UUID, sourceStart: Double, sourceDuration: Double, orderIndex: Int) {
        self.id = id
        self.assetID = assetID
        self.sourceStart = sourceStart
        self.sourceDuration = sourceDuration
        self.orderIndex = orderIndex
    }
}

@Model
final class ProjectSettingsModel {
    var identifier: String
    var projectName: String
    var lastSpeechScript: String = ""

    init(identifier: String, projectName: String, lastSpeechScript: String = "") {
        self.identifier = identifier
        self.projectName = projectName
        self.lastSpeechScript = lastSpeechScript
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
