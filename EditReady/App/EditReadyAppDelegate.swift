import AppKit

final class EditReadyAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        showMainWindowIfNeeded()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindowIfNeeded()
        }
        return true
    }

    private func showMainWindowIfNeeded() {
        guard let window = NSApp.windows.first(where: { $0.canBecomeMain }) else { return }
        window.makeKeyAndOrderFront(nil)
    }
}
