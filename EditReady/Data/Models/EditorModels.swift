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
