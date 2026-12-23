import AppKit
import Foundation
import SwiftUI
import Testing

@MainActor
enum ViewHost {
    @discardableResult
    static func render<V: View>(
        _ view: V,
        size: CGSize = CGSize(width: 1200, height: 800)
    ) -> NSImage? {
        var image: NSImage?
        autoreleasepool {
            let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
            renderer.scale = 1
            image = renderer.nsImage
        }
        drainRunLoop()
        return image
    }

    static func drainRunLoop(seconds: TimeInterval = 0.05) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    static func hostInWindow<V: View>(
        _ view: V,
        size: CGSize = CGSize(width: 1200, height: 800)
    ) {
        let hostingView = NSHostingView(rootView: view)
        hostingView.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.contentView = hostingView
        window.orderBack(nil)
        hostingView.layoutSubtreeIfNeeded()
        drainRunLoop(seconds: 0.2)
        window.orderOut(nil)
        window.contentView = nil
        drainRunLoop(seconds: 0.2)
    }
}
