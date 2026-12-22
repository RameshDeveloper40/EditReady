import Foundation

@MainActor
protocol FrameColorStatisticsProviding {
    func statistics(for assetID: UUID, at seconds: Double) async throws -> ColorStatistics
}
