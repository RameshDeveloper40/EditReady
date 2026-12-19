import Foundation

nonisolated enum MediaKind: String, Sendable {
    case video
    case audio
}

nonisolated struct MediaAsset: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let duration: Double
    let kind: MediaKind
    let frameRate: Double

    init(id: UUID = UUID(), name: String, duration: Double, kind: MediaKind, frameRate: Double = 30) {
        self.id = id
        self.name = name
        self.duration = duration
        self.kind = kind
        self.frameRate = frameRate
    }
}
