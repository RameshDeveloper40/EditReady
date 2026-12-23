import AppKit
import Foundation
import Testing
@testable import EditReady

@MainActor
private final class EdgeStubLogExporting: LogExporting {
    var text = "line one\nline two"
    var error: Error?
    var requestedDates: [Date] = []

    func captureLogs(since date: Date) async throws -> String {
        requestedDates.append(date)
        if let error { throw error }
        return text
    }
}

@MainActor
private final class SuspendingLogExporting: LogExporting {
    var continuation: CheckedContinuation<String, Error>?
    var startedCount = 0

    func captureLogs(since date: Date) async throws -> String {
        startedCount += 1
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func resume(with text: String) {
        continuation?.resume(returning: text)
        continuation = nil
    }
}

@Suite("Debug logs edge cases")
@MainActor
struct DebugLogsEdgeCaseTests {
    @Test func emptyCaptureSaysThereWereNoEntries() async {
        let stub = EdgeStubLogExporting()
        stub.text = ""
        let viewModel = DebugLogsViewModel(logExporting: stub)

        await viewModel.capture()

        #expect(viewModel.logText.isEmpty)
        #expect(viewModel.statusMessage == "No log entries in the last hour.")
    }

    @Test func captureAsksForTheConfiguredWindow() async throws {
        let stub = EdgeStubLogExporting()
        let viewModel = DebugLogsViewModel(logExporting: stub, captureWindow: 120)

        let before = Date()
        await viewModel.capture()
        let after = Date()

        let requested = try #require(stub.requestedDates.first)
        #expect(requested >= before.addingTimeInterval(-121))
        #expect(requested <= after.addingTimeInterval(-119))
    }

    @Test func saveFailureReportsTheReason() {
        let viewModel = DebugLogsViewModel(logExporting: EdgeStubLogExporting())
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let url = missingDirectory.appendingPathComponent("logs.txt")

        viewModel.save(to: url)

        #expect(viewModel.statusMessage.hasPrefix("Save failed:"))
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func copyPutsTheTextOnThePasteboard() async {
        let viewModel = DebugLogsViewModel(logExporting: EdgeStubLogExporting())
        await viewModel.capture()

        viewModel.copyToClipboard()

        #expect(viewModel.statusMessage == "Copied to the clipboard.")
        #expect(NSPasteboard.general.string(forType: .string) == "line one\nline two")
    }

    @Test func copyWithNothingCapturedKeepsTheStatus() {
        let viewModel = DebugLogsViewModel(logExporting: EdgeStubLogExporting())
        let before = viewModel.statusMessage

        viewModel.copyToClipboard()

        #expect(viewModel.statusMessage == before)
    }

    @Test func captureIgnoresASecondCallWhileTheFirstIsRunning() async {
        let stub = SuspendingLogExporting()
        let viewModel = DebugLogsViewModel(logExporting: stub)
        let firstCapture = Task { await viewModel.capture() }
        await Task.yield()
        #expect(viewModel.isCapturing)

        await viewModel.capture()

        #expect(stub.startedCount == 1)
        stub.resume(with: "done")
        await firstCapture.value
        #expect(!viewModel.isCapturing)
        #expect(viewModel.logText == "done")
    }
}
