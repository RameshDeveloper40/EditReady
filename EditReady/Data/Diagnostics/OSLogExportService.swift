import Foundation
import OSLog

struct OSLogExportService: LogExporting {
    func captureLogs(since date: Date) async throws -> String {
        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let entries = try store.getEntries(at: store.position(date: date))
        var lines: [String] = []
        for entry in entries {
            guard let logEntry = entry as? OSLogEntryLog else { continue }
            lines.append(
                Self.formatLine(
                    date: logEntry.date,
                    level: logEntry.level,
                    subsystem: logEntry.subsystem,
                    category: logEntry.category,
                    message: logEntry.composedMessage
                )
            )
        }
        return lines.joined(separator: "\n")
    }

    nonisolated static func formatLine(
        date: Date,
        level: OSLogEntryLog.Level,
        subsystem: String,
        category: String,
        message: String
    ) -> String {
        let timestamp = date.formatted(
            Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "UTC") ?? .current)
        )
        let subsystemName = subsystem.isEmpty ? "EditReady" : subsystem
        return "\(timestamp) [\(levelName(level))] \(subsystemName)/\(category) \(message)"
    }

    nonisolated static func levelName(_ level: OSLogEntryLog.Level) -> String {
        switch level {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .notice: return "NOTICE"
        case .error: return "ERROR"
        case .fault: return "FAULT"
        default: return "LOG"
        }
    }
}
