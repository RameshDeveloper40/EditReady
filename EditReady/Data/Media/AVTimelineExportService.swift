import AVFoundation
import Foundation

struct AVTimelineExportService: TimelineExportService {
    private let builder: AVCompositionBuilder

    init(mediaLibrary: any MediaLibraryRepository) {
        builder = AVCompositionBuilder(mediaLibrary: mediaLibrary)
    }

    func export(
        timeline: Timeline,
        captions: [CaptionCue],
        captionStyles: CaptionStyleSettings,
        range: TimeRange?,
        target: ExportTarget,
        canvas: CanvasSize,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL {
        let composition = try await builder.makeComposition(for: timeline)
        let videoComposition = try await makeVideoComposition(
            for: composition,
            timeline: timeline,
            captions: captions,
            captionStyles: captionStyles,
            canvas: canvas
        )
        do {
            return try await runExport(
                composition: composition,
                videoComposition: videoComposition,
                range: range,
                fileLengthLimit: target.fileLengthLimit,
                to: url,
                progressHandler: progressHandler
            )
        } catch {
            guard target.fileLengthLimit != nil else { throw error }
            return try await runExport(
                composition: composition,
                videoComposition: videoComposition,
                range: range,
                fileLengthLimit: nil,
                to: url,
                progressHandler: progressHandler
            )
        }
    }

    private func runExport(
        composition: AVComposition,
        videoComposition: AVVideoComposition?,
        range: TimeRange?,
        fileLengthLimit: Int64?,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL {
        guard let session = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw MediaCompositionError.exportUnavailable
        }
        session.videoComposition = videoComposition
        if let range {
            session.timeRange = CMTimeRange(
                start: CMTime(seconds: range.start, preferredTimescale: 600),
                duration: CMTime(seconds: range.duration, preferredTimescale: 600)
            )
        }
        if let fileLengthLimit {
            session.fileLengthLimit = fileLengthLimit
        }
        let fileType: AVFileType = session.supportedFileTypes.contains(.mp4) ? .mp4 : .mov
        let outputURL = url.deletingPathExtension().appendingPathExtension(fileType == .mp4 ? "mp4" : "mov")
        try? FileManager.default.removeItem(at: outputURL)
        let progressTask = progressHandler.map { report in
            Task {
                while !Task.isCancelled {
                    report(Double(session.progress))
                    try? await Task.sleep(for: .milliseconds(200))
                }
            }
        }
        defer { progressTask?.cancel() }
        try await session.export(to: outputURL, as: fileType)
        progressHandler?(1)
        return outputURL
    }

    private func makeVideoComposition(
        for composition: AVComposition,
        timeline: Timeline,
        captions: [CaptionCue],
        captionStyles: CaptionStyleSettings,
        canvas: CanvasSize
    ) async throws -> AVVideoComposition? {
        let needsOverlay = !captions.isEmpty || !timeline.titles.isEmpty
        let overlayTool = needsOverlay
            ? TimelineOverlayAnimation.makeTool(
                captions: captions,
                captionStyles: captionStyles,
                titles: timeline.titles,
                renderSize: CGSize(width: canvas.width, height: canvas.height),
                totalDuration: composition.duration.seconds
            )
            : nil
        return try await ColorVideoComposition.makeVideoComposition(
            for: composition,
            timeline: timeline,
            canvas: canvas,
            animationTool: overlayTool
        )
    }
}
