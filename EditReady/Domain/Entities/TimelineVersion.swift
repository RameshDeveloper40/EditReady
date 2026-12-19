import Foundation

nonisolated enum TimelineVersionKind: String, Codable, Sendable {
    case automatic
    case manual
}

nonisolated struct TimelineVersion: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String?
    let kind: TimelineVersionKind
    let timeline: Timeline
    let createdAt: Date

    init(
        id: UUID = UUID(),
        name: String? = nil,
        kind: TimelineVersionKind,
        timeline: Timeline,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.timeline = timeline
        self.createdAt = createdAt
    }
}
