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
        range: TimeRange?,
        target: ExportTarget,
        to url: URL
    ) async throws -> URL {
        let composition = try await builder.makeComposition(for: timeline)
        let videoComposition = try await makeVideoComposition(
            for: composition,
            timeline: timeline,
            captions: captions
        )
        do {
            return try await runExport(
                composition: composition,
                videoComposition: videoComposition,
                range: range,
                fileLengthLimit: target.fileLengthLimit,
                to: url
            )
        } catch {
            guard target.fileLengthLimit != nil else { throw error }
            return try await runExport(
                composition: composition,
                videoComposition: videoComposition,
                range: range,
                fileLengthLimit: nil,
                to: url
            )
        }
    }

    private func runExport(
        composition: AVComposition,
        videoComposition: AVVideoComposition?,
        range: TimeRange?,
        fileLengthLimit: Int64?,
        to url: URL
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
        try await session.export(to: outputURL, as: fileType)
        return outputURL
    }

    private func makeVideoComposition(
        for composition: AVComposition,
        timeline: Timeline,
        captions: [CaptionCue]
    ) async throws -> AVVideoComposition? {
        let colorComposition = try await ColorVideoComposition.makeVideoComposition(
            for: composition,
            timeline: timeline
        )
        let needsOverlay = !captions.isEmpty || !timeline.titles.isEmpty
        guard colorComposition != nil || needsOverlay else { return nil }

        let renderSize: CGSize
        let frameDuration: CMTime
        if let colorComposition {
            renderSize = colorComposition.renderSize
            frameDuration = colorComposition.frameDuration
        } else {
            let base = try await AVVideoComposition.videoComposition(withPropertiesOf: composition)
            renderSize = base.renderSize
            frameDuration = base.frameDuration
        }

        let overlayTool = needsOverlay
            ? TimelineOverlayAnimation.makeTool(
                captions: captions,
                titles: timeline.titles,
                renderSize: renderSize,
                totalDuration: composition.duration.seconds
            )
            : nil

        if let colorComposition {
            colorComposition.animationTool = overlayTool
            return colorComposition
        }

        let base = try await AVVideoComposition.videoComposition(withPropertiesOf: composition)
        var configuration = AVVideoComposition.Configuration()
        configuration.renderSize = renderSize
        configuration.frameDuration = frameDuration
        configuration.instructions = base.instructions
        configuration.animationTool = overlayTool
        return AVVideoComposition(configuration: configuration)
    }
}
