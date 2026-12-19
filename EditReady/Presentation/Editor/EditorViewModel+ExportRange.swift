import Foundation

extension EditorViewModel {
    var effectiveExportRange: TimeRange? {
        guard let range = exportRange.range else { return nil }
        let timelineDuration = timeline.duration
        let start = min(range.start, timelineDuration)
        let end = min(range.end, timelineDuration)
        guard end > start else { return nil }
        return TimeRange(start: start, duration: end - start)
    }

    func markInAtPlayhead() {
        exportRange.markIn(at: playheadSeconds, timelineDuration: timeline.duration)
    }

    func markOutAtPlayhead() {
        exportRange.markOut(at: playheadSeconds, timelineDuration: timeline.duration)
    }

    func clearExportRange() {
        exportRange.clear()
    }
}
