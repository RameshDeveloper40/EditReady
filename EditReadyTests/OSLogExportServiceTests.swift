import Foundation
import OSLog
import Testing
@testable import EditReady

@Suite("OS log export formatting")
struct OSLogExportServiceTests {
    @Test func levelNamesCoverEveryLevel() {
        #expect(OSLogExportService.levelName(.debug) == "DEBUG")
        #expect(OSLogExportService.levelName(.info) == "INFO")
        #expect(OSLogExportService.levelName(.notice) == "NOTICE")
        #expect(OSLogExportService.levelName(.error) == "ERROR")
        #expect(OSLogExportService.levelName(.fault) == "FAULT")
        #expect(OSLogExportService.levelName(.undefined) == "LOG")
    }

    @Test func formatLineFallsBackToTheEditReadySubsystem() {
        let line = OSLogExportService.formatLine(
            date: Date(timeIntervalSince1970: 0),
            level: .info,
            subsystem: "",
            category: "Editor",
            message: "hello"
        )

        #expect(line == "1970-01-01T00:00:00Z [INFO] EditReady/Editor hello")
    }

    @Test func formatLineKeepsTheGivenSubsystem() {
        let line = OSLogExportService.formatLine(
            date: Date(timeIntervalSince1970: 0),
            level: .fault,
            subsystem: "com.example.app",
            category: "Network",
            message: "timed out"
        )

        #expect(line == "1970-01-01T00:00:00Z [FAULT] com.example.app/Network timed out")
    }

    @Test func captureLogsIncludesRecentProcessEntries() async throws {
        let marker = "OSLog capture marker \(UUID().uuidString)"
        Logger(subsystem: "EditReady", category: "OSLogExportServiceTests")
            .notice("\(marker, privacy: .public)")

        let text = try await OSLogExportService()
            .captureLogs(since: Date().addingTimeInterval(-60))

        #expect(text.contains("[NOTICE] EditReady/OSLogExportServiceTests"))
        #expect(text.contains(marker))
    }
}
