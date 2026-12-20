import Foundation

nonisolated struct ExportTarget: Equatable, Sendable {
    let megabytes: Double?

    init(megabytes: Double? = nil) {
        if let megabytes, megabytes > 0 {
            self.megabytes = megabytes
        } else {
            self.megabytes = nil
        }
    }

    static let quality = ExportTarget()

    var fileLengthLimit: Int64? {
        guard let megabytes else { return nil }
        return Int64(megabytes * 1024 * 1024)
    }

    var label: String {
        guard let megabytes else { return "Best quality" }
        return String(format: "Max %.0f MB", megabytes)
    }
}

extension EditorViewModel {
    var exportTarget: ExportTarget {
        ExportTarget(megabytes: exportTargetMegabytes)
    }

    func reportIfExportMissedTarget(_ exportedURL: URL, target: ExportTarget) {
        guard let limit = target.fileLengthLimit,
              let megabytes = target.megabytes,
              let size = (try? FileManager.default.attributesOfItem(atPath: exportedURL.path)[.size]) as? Int64,
              size > limit else { return }
        presentNotice(
            String(
                format: "The export finished, but it is larger than the %.0f MB maximum.",
                megabytes
            )
        )
    }
}
