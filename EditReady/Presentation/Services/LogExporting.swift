import Foundation

@MainActor
protocol LogExporting {
    func captureLogs(since date: Date) async throws -> String
}
