import AVFoundation
import Foundation

@MainActor
protocol TimelinePlaybackService {
    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize) async throws -> AVPlayerItem
    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize, speechRanges: [TimeRange]) async throws -> AVPlayerItem
}

extension TimelinePlaybackService {
    func makePlayerItem(for timeline: Timeline, canvas: CanvasSize, speechRanges: [TimeRange]) async throws -> AVPlayerItem {
        try await makePlayerItem(for: timeline, canvas: canvas)
    }
}

@MainActor
protocol TimelineExportService {
    func export(timeline: Timeline, captions: [CaptionCue], captionStyles: CaptionStyleSettings, range: TimeRange?, target: ExportTarget, canvas: CanvasSize, to url: URL, progressHandler: (@MainActor @Sendable (Double) -> Void)?) async throws -> URL
}

extension TimelineExportService {
    func export(timeline: Timeline, captions: [CaptionCue], captionStyles: CaptionStyleSettings, range: TimeRange?, target: ExportTarget, canvas: CanvasSize, to url: URL) async throws -> URL {
        try await export(
            timeline: timeline,
            captions: captions,
            captionStyles: captionStyles,
            range: range,
            target: target,
            canvas: canvas,
            to: url,
            progressHandler: nil
        )
    }
}

@MainActor
protocol TranscriptionService {
    func transcribe(assetID: UUID) async throws -> [TranscriptWord]
}

@MainActor
protocol DocumentExportService {
    func write(_ text: String, to url: URL) async throws
}

@MainActor
protocol WaveformService {
    func peaks(for assetID: UUID, bucketCount: Int) async throws -> [Float]
}

@MainActor
protocol SceneDetectionService {
    func detectSceneCuts(in assetID: UUID) async throws -> [Double]
}

nonisolated protocol StillImageMaterializer {
    func materialize(imageURL: URL, duration: Double) async throws -> URL
}
