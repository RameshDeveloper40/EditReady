import Foundation

nonisolated struct MediaLibraryCatalogItem: Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let summary: String
    let durationSeconds: Double
    let kind: MediaKind

    init(id: String, title: String, summary: String, durationSeconds: Double, kind: MediaKind = .audio) {
        self.id = id
        self.title = title
        self.summary = summary
        self.durationSeconds = durationSeconds
        self.kind = kind
    }
}

nonisolated enum MediaLibraryCatalog {
    static let items: [MediaLibraryCatalogItem] = [
        MediaLibraryCatalogItem(
            id: "calm-pad",
            title: "Calm Pad",
            summary: "Soft C major pad for beds and transitions.",
            durationSeconds: 8
        ),
        MediaLibraryCatalogItem(
            id: "upbeat-pulse",
            title: "Upbeat Pulse",
            summary: "Steady 120 BPM pulse for intros and lower thirds.",
            durationSeconds: 6
        ),
        MediaLibraryCatalogItem(
            id: "soft-whoosh",
            title: "Soft Whoosh",
            summary: "Short filtered noise sweep for scene changes.",
            durationSeconds: 1.2
        ),
        MediaLibraryCatalogItem(
            id: "ui-click",
            title: "UI Click",
            summary: "Short interface click for highlights and pops.",
            durationSeconds: 0.18
        )
    ]

    static func item(id: String) -> MediaLibraryCatalogItem? {
        items.first { $0.id == id }
    }
}
