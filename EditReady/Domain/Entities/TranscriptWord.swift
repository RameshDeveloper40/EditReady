import Foundation

nonisolated struct TranscriptWord: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let text: String
    let sourceRange: TimeRange
    var speaker: String?

    init(id: UUID = UUID(), text: String, sourceRange: TimeRange, speaker: String? = nil) {
        self.id = id
        self.text = text
        self.sourceRange = sourceRange
        self.speaker = speaker
    }
}

nonisolated struct CaptionCue: Equatable, Sendable {
    let text: String
    let range: TimeRange
    var sourceAssetID: UUID? = nil
}
