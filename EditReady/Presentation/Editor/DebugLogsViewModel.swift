import AppKit
import Observation

@Observable
final class DebugLogsViewModel {
    private let logExporting: any LogExporting
    private let captureWindow: TimeInterval

    var logText = ""
    var statusMessage = "Capture the logs, then copy or save them."
    private(set) var isCapturing = false

    init(logExporting: any LogExporting, captureWindow: TimeInterval = 60 * 60) {
        self.logExporting = logExporting
        self.captureWindow = captureWindow
    }

    func capture() async {
        guard !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        do {
            let text = try await logExporting.captureLogs(
                since: Date().addingTimeInterval(-captureWindow)
            )
            logText = text
            statusMessage = text.isEmpty
                ? "No log entries in the last hour."
                : "Captured \(text.split(separator: "\n").count) lines."
        } catch {
            statusMessage = "Log capture failed: \(error.localizedDescription)"
        }
    }

    func copyToClipboard() {
        guard !logText.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(logText, forType: .string)
        statusMessage = "Copied to the clipboard."
    }

    func save(to url: URL) {
        do {
            try logText.write(to: url, atomically: true, encoding: .utf8)
            statusMessage = "Saved to \(url.lastPathComponent)."
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }
}
