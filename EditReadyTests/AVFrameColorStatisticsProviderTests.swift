import AVFoundation
import Foundation
import Testing
@testable import EditReady

@Suite("Frame color statistics")
@MainActor
struct AVFrameColorStatisticsProviderTests {
    @Test func brightFrameReportsHighMeans() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie(fillValue: { _ in 255 })
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let provider = AVFrameColorStatisticsProvider(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        )

        let statistics = try await provider.statistics(for: UUID(), at: 0.5)

        #expect(statistics.meanRed > 0.9)
        #expect(statistics.meanGreen > 0.9)
        #expect(statistics.meanBlue > 0.9)
    }

    @Test func darkFrameReportsLowEqualMeans() async throws {
        let sourceURL = try await TestMovieFactory.makeMovie(fillValue: { _ in 0x40 })
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        let provider = AVFrameColorStatisticsProvider(
            mediaLibrary: PipelineMediaLibrary(mediaURL: sourceURL)
        )

        let statistics = try await provider.statistics(for: UUID(), at: 0.5)

        #expect(statistics.meanRed > 0.1 && statistics.meanRed < 0.4)
        #expect(abs(statistics.meanRed - statistics.meanGreen) < 0.05)
        #expect(abs(statistics.meanGreen - statistics.meanBlue) < 0.05)
    }

    @Test func unreadableMediaThrows() async {
        let missingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        let provider = AVFrameColorStatisticsProvider(
            mediaLibrary: PipelineMediaLibrary(mediaURL: missingURL)
        )

        do {
            _ = try await provider.statistics(for: UUID(), at: 0)
            Issue.record("Expected sampling missing media to throw")
        } catch {}
    }
}
