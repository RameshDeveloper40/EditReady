import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EditorMenuCommands: Commands {
    let editor: EditorViewModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Project") { confirmNewProject() }
                .keyboardShortcut("n", modifiers: [.command])
            Button("Open…") { openFCPXML() }
                .keyboardShortcut("o", modifiers: [.command])
            Button("Import Media…") { importMedia() }
                .keyboardShortcut("i", modifiers: [.command])
            Button("Save") { Task { await editor.persistAndRefresh() } }
                .keyboardShortcut("s", modifiers: [.command])
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { Task { await editor.undo() } }
                .keyboardShortcut("z", modifiers: [.command])
                .disabled(!editor.canUndo)
            Button("Redo") { Task { await editor.redo() } }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!editor.canRedo)
        }
        CommandMenu("Export") {
            Button("Export Video…") { exportVideo(includeCaptions: false) }
                .disabled(editor.timeline.isEmpty)
            Button("Export Video with Captions…") { exportVideo(includeCaptions: true) }
                .disabled(editor.captionCues.isEmpty)
            Button("Export Captions (SRT)…") { exportCaptions() }
                .disabled(editor.captionCues.isEmpty)
            Button("Export EDL…") { exportFile(extension: "edl", defaultName: "Edit.edl") { url in
                await editor.exportEDL(to: url)
            } }
            .disabled(editor.timeline.isEmpty)
            Button("Export FCPXML…") { exportFile(extension: "fcpxml", defaultName: "Edit.fcpxml") { url in
                await editor.exportFCPXML(to: url)
            } }
            .disabled(editor.timeline.isEmpty)
        }
    }

    private func confirmNewProject() {
        let alert = NSAlert()
        alert.messageText = "Start a new project?"
        alert.informativeText = "This clears the current timeline. Undo can restore it."
        alert.addButton(withTitle: "New Project")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task { await editor.newProject() }
    }

    private func openFCPXML() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "fcpxml") ?? .xml, .xml]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            editor.beginFCPXMLImport(from: url)
        }
    }

    private func importMedia() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .audio]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let urls = panel.urls
        Task { await editor.importMedia(from: urls) }
    }

    private func exportVideo(includeCaptions: Bool) {
        guard let url = NSSavePanel.present(contentType: .mpeg4Movie, defaultName: "Edit.mp4") else { return }
        Task { await editor.enqueueExport(to: url, includeCaptions: includeCaptions) }
    }

    private func exportCaptions() {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: "srt") ?? .plainText,
            defaultName: "Captions.srt"
        ) else { return }
        Task { await editor.exportCaptions(to: url) }
    }

    private func exportFile(
        extension fileExtension: String,
        defaultName: String,
        action: @escaping (URL) async -> Void
    ) {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: fileExtension) ?? .xml,
            defaultName: defaultName
        ) else { return }
        Task { await action(url) }
    }
}
