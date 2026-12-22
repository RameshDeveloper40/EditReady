import Foundation
import OSLog
import Testing
@testable import EditReady

@MainActor
private final class StubLogExporting: LogExporting {
    var text = "line one\nline two"
    var error: Error?

    func captureLogs(since date: Date) async throws -> String {
        if let error { throw error }
        return text
    }
}

private struct LogExportFailure: LocalizedError {
    var errorDescription: String? { "Log store unavailable" }
}

@Suite("Debug logs")
@MainActor
struct DebugLogsTests {
    @Test func captureStoresText() async {
        let viewModel = DebugLogsViewModel(logExporting: StubLogExporting())

        await viewModel.capture()

        #expect(viewModel.logText == "line one\nline two")
        #expect(viewModel.statusMessage == "Captured 2 lines.")
    }

    @Test func captureFailureShowsReason() async {
        let stub = StubLogExporting()
        stub.error = LogExportFailure()
        let viewModel = DebugLogsViewModel(logExporting: stub)

        await viewModel.capture()

        #expect(viewModel.logText.isEmpty)
        #expect(viewModel.statusMessage == "Log capture failed: Log store unavailable")
    }

    @Test func saveWritesCapturedText() async throws {
        let viewModel = DebugLogsViewModel(logExporting: StubLogExporting())
        await viewModel.capture()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("EditReady-logs-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }

        viewModel.save(to: url)

        #expect(try String(contentsOf: url, encoding: .utf8) == "line one\nline two")
        #expect(viewModel.statusMessage.hasPrefix("Saved to "))
    }

    @Test func formattedLineIsStable() {
        let line = OSLogExportService.formatLine(
            date: Date(timeIntervalSince1970: 0),
            level: .error,
            subsystem: "EditReady",
            category: "MCP",
            message: "boom"
        )

        #expect(line == "1970-01-01T00:00:00Z [ERROR] EditReady/MCP boom")
    }
}
