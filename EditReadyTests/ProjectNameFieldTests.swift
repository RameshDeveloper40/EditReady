import AppKit
import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Project name field")
@MainActor
struct ProjectNameFieldTests {
    @Test(arguments: [
        "Untitled Project",
        "",
        "A very long project name that overflows the field",
        "   padded name   "
    ])
    func rendersName(name: String) {
        ViewHost.render(
            ProjectNameField(name: name, onRename: { _ in }),
            size: CGSize(width: 320, height: 40)
        )
    }
}

@Suite("Project name field editing")
@MainActor
struct ProjectNameFieldEditingTests {
    private final class RenameRecorder {
        var names: [String] = []
    }

    private func makeHostedField(
        name: String,
        recorder: RenameRecorder
    ) -> (window: NSWindow, hostingView: NSHostingView<ProjectNameField>) {
        let hostingView = NSHostingView(
            rootView: ProjectNameField(name: name, onRename: { recorder.names.append($0) })
        )
        hostingView.frame = CGRect(x: 0, y: 0, width: 400, height: 60)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.makeKeyAndOrderFront(nil)
        ViewHost.drainRunLoop(seconds: 0.3)
        return (window, hostingView)
    }

    private func findTextField(in view: NSView) -> NSTextField? {
        if let textField = view as? NSTextField { return textField }
        for subview in view.subviews {
            if let found = findTextField(in: subview) { return found }
        }
        return nil
    }

    private func edit(_ text: String, in window: NSWindow, textField: NSTextField) throws {
        window.makeFirstResponder(textField)
        ViewHost.drainRunLoop(seconds: 0.1)
        let editor = try #require(textField.currentEditor() as? NSTextView)
        editor.selectAll(nil)
        editor.insertText(
            text,
            replacementRange: NSRange(location: 0, length: editor.string.utf16.count)
        )
        ViewHost.drainRunLoop(seconds: 0.1)
    }

    @Test func focusLossCommitsTheTrimmedName() throws {
        let recorder = RenameRecorder()
        let (window, hostingView) = makeHostedField(name: "Old", recorder: recorder)
        defer { window.orderOut(nil) }
        let textField = try #require(findTextField(in: hostingView))

        try edit("  New Name  ", in: window, textField: textField)
        window.makeFirstResponder(nil)
        ViewHost.drainRunLoop(seconds: 0.3)

        #expect(recorder.names == ["New Name"])
    }

    @Test func returnKeySubmitsTheTrimmedName() throws {
        let recorder = RenameRecorder()
        let (window, hostingView) = makeHostedField(name: "Old", recorder: recorder)
        defer { window.orderOut(nil) }
        let textField = try #require(findTextField(in: hostingView))

        try edit("Submitted ", in: window, textField: textField)
        let editor = try #require(textField.currentEditor() as? NSTextView)
        editor.insertNewline(nil)
        ViewHost.drainRunLoop(seconds: 0.3)

        #expect(recorder.names == ["Submitted"])
    }

    @Test func focusLossKeepsTheNameWhenNothingChanged() throws {
        let recorder = RenameRecorder()
        let (window, hostingView) = makeHostedField(name: "Old", recorder: recorder)
        defer { window.orderOut(nil) }
        let textField = try #require(findTextField(in: hostingView))

        try edit("Old", in: window, textField: textField)
        window.makeFirstResponder(nil)
        ViewHost.drainRunLoop(seconds: 0.3)

        #expect(recorder.names.isEmpty)
        #expect(textField.stringValue == "Old")
    }

    @Test func emptyDraftIsDiscarded() throws {
        let recorder = RenameRecorder()
        let (window, hostingView) = makeHostedField(name: "Old", recorder: recorder)
        defer { window.orderOut(nil) }
        let textField = try #require(findTextField(in: hostingView))

        try edit("   ", in: window, textField: textField)
        window.makeFirstResponder(nil)
        ViewHost.drainRunLoop(seconds: 0.3)

        #expect(recorder.names.isEmpty)
        #expect(textField.stringValue == "Old")
    }
}
