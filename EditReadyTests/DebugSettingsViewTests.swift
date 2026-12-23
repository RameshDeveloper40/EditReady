import Foundation
import SwiftUI
import Testing
@testable import EditReady

@MainActor
private final class StubDebugLogExporting: LogExporting {
    var text = "2026-01-01T00:00:00Z [INFO] EditReady/Test first line\nsecond line"
    var error: Error?

    func captureLogs(since date: Date) async throws -> String {
        if let error { throw error }
        return text
    }
}

@Suite("Debug settings view")
@MainActor
struct DebugSettingsViewTests {
    @Test func rendersWithSystemLogExporting() {
        ViewHost.render(DebugSettingsView(logExporting: OSLogExportService()))
    }

    @Test func rendersWithStubLogExporting() {
        ViewHost.render(DebugSettingsView(logExporting: StubDebugLogExporting()))
    }

}
