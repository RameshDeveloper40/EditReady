import Foundation

extension Double {
    nonisolated var clockLabel: String {
        let safeValue = max(0, self)
        let minutes = Int(safeValue) / 60
        let seconds = Int(safeValue) % 60
        let hundredths = Int((safeValue - floor(safeValue)) * 100)
        return String(format: "%02d:%02d.%02d", minutes, seconds, hundredths)
    }

    nonisolated var shortClockLabel: String {
        let safeValue = max(0, self)
        return String(format: "%02d:%02d", Int(safeValue) / 60, Int(safeValue) % 60)
    }
}
