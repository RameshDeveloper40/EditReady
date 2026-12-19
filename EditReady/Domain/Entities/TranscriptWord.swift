import Foundation

nonisolated struct TranscriptWord: Identifiable, Equatable, Sendable {
    let id: UUID
    let text: String
    let sourceRange: TimeRange

    init(id: UUID = UUID(), text: String, sourceRange: TimeRange) {
        self.id = id
        self.text = text
        self.sourceRange = sourceRange
    }
}

nonisolated struct CaptionCue: Equatable, Sendable {
    let text: String
    let range: TimeRange
    var sourceAssetID: UUID? = nil
}
