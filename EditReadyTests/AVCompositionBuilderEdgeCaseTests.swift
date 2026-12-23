import AVFoundation
import Foundation
import Testing
@testable import EditReady

@Suite("Waveform service edge cases")
@MainActor
struct AVWaveformServiceEdgeCaseTests {
    @Test func zeroBucketsReturnNoPeaksWithoutTouchingMedia() async throws {
        let service = AVWaveformService(
            mediaLibrary: PipelineMediaLibrary(mediaURL: URL(fileURLWithPath: "/nonexistent"))
        )

        #expect(try await service.peaks(for: UUID(), bucketCount: 0).isEmpty)
    }

    @Test func unreadableMediaThrows() async {
        let missingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        let service = AVWaveformService(mediaLibrary: PipelineMediaLibrary(mediaURL: missingURL))

        await #expect(throws: (any Error).self) {
            _ = try await service.peaks(for: UUID(), bucketCount: 10)
        }
    }

    @Test func moreBucketsThanSamplesStillReturnsEveryBucket() async throws {
        let audioURL = try TestMovieFactory.makeToneAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let service = AVWaveformService(mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL))

        let peaks = try await service.peaks(for: UUID(), bucketCount: 500_000)

        #expect(peaks.count == 500_000)
        #expect(peaks.contains { $0 > 0.2 })
        #expect(peaks.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    @Test func readFailureDescribesItself() {
        #expect(WaveformError.readFailed.errorDescription == "The audio waveform could not be read.")
    }
}

@Suite("Composition builder edge cases")
@MainActor
struct AVCompositionBuilderEdgeCaseTests {
    @Test func audioTrackClipWithoutAudioIsSkipped() async throws {
        let movieURL = try await TestMovieFactory.makeMovie()
        defer { try? FileManager.default.removeItem(at: movieURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 0.5))],
            audioTracks: [[
                TimelineAudioClip(
                    assetID: UUID(),
                    sourceRange: TimeRange(start: 0, duration: 0.5),
                    timelineStart: 1
                )
            ]]
        )

        let built = try await AVCompositionBuilder(
            mediaLibrary: PipelineMediaLibrary(mediaURL: movieURL)
        ).makeComposition(for: timeline)

        #expect(abs(built.composition.duration.seconds - 0.5) < 0.1)
    }

    @Test func audioClipsProduceAnAudioMix() async throws {
        let audioURL = try TestMovieFactory.makeToneAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 0.5))]
        )

        let built = try await AVCompositionBuilder(
            mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL)
        ).makeComposition(for: timeline)

        #expect(built.audioMix != nil)
        #expect(built.audioMix?.inputParameters.count == 1)
    }

    @Test func compositionErrorExplainsItself() {
        #expect(
            MediaCompositionError.exportUnavailable.errorDescription
                == "The timeline could not be prepared for export."
        )
    }

    @Test func emptyTimelineBuildsAnEmptyComposition() async throws {
        let built = try await AVCompositionBuilder(
            mediaLibrary: PipelineMediaLibrary(mediaURL: URL(fileURLWithPath: "/nonexistent"))
        ).makeComposition(for: Timeline())

        #expect(built.composition.duration.seconds == 0)
        #expect(built.audioMix == nil)
        #expect(built.videoTransforms.isEmpty)
    }
}
