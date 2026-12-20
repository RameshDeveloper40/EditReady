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

    func markInAtPlayhead() async {
        exportRange.markIn(at: playheadSeconds, timelineDuration: timeline.duration)
        await persistExportRangeMarkers()
    }

    func markOutAtPlayhead() async {
        exportRange.markOut(at: playheadSeconds, timelineDuration: timeline.duration)
        await persistExportRangeMarkers()
    }

    func clearExportRange() async {
        exportRange.clear()
        await persistExportRangeMarkers()
    }

    func loadExportRangeMarkers() async {
        do {
            guard let markers = try await projectSettingsRepository.loadExportRangeMarkers() else { return }
            exportRange.inPoint = markers.inPoint
            exportRange.outPoint = markers.outPoint
        } catch {
            present(error)
        }
    }

    private func persistExportRangeMarkers() async {
        do {
            try await projectSettingsRepository.saveExportRangeMarkers(
                ExportRangeMarkers(inPoint: exportRange.inPoint, outPoint: exportRange.outPoint)
            )
        } catch {
            present(error)
        }
    }
}
