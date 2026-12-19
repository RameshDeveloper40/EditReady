import Foundation
import Observation

@Observable
final class ExportRangeState {
    var inPoint: Double?
    var outPoint: Double?

    var range: TimeRange? {
        guard let inPoint, let outPoint, outPoint > inPoint else { return nil }
        return TimeRange(start: inPoint, duration: outPoint - inPoint)
    }

    func markIn(at time: Double, timelineDuration: Double) {
        let clamped = time.clamped(to: 0...max(timelineDuration, 0))
        inPoint = clamped
        if let outPoint, outPoint <= clamped {
            self.outPoint = nil
        }
    }

    func markOut(at time: Double, timelineDuration: Double) {
        let clamped = time.clamped(to: 0...max(timelineDuration, 0))
        outPoint = clamped
        if let inPoint, inPoint >= clamped {
            self.inPoint = nil
        }
    }

    func clear() {
        inPoint = nil
        outPoint = nil
    }
}
