import AppKit
import UniformTypeIdentifiers

extension NSSavePanel {
    static func present(contentType: UTType, defaultName: String) -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [contentType]
        panel.nameFieldStringValue = defaultName
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }
}
