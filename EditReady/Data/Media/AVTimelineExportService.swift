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
        let built = try await builder.makeComposition(for: timeline, speechRanges: captions.map(\.range))
        let videoComposition = try await makeVideoComposition(
            for: built,
            timeline: timeline,
            captions: captions,
            captionStyles: captionStyles,
            canvas: canvas
        )
        do {
            return try await runExport(
                composition: built.composition,
                videoComposition: videoComposition,
                audioMix: built.audioMix,
                range: range,
                fileLengthLimit: target.fileLengthLimit,
                to: url,
                progressHandler: progressHandler
            )
        } catch {
            if error is CancellationError || Task.isCancelled {
                throw CancellationError()
            }
            guard target.fileLengthLimit != nil,
                  Self.isFileLengthLimitFailure(error) else { throw error }
            return try await runExport(
                composition: built.composition,
                videoComposition: videoComposition,
                audioMix: built.audioMix,
                range: range,
                fileLengthLimit: nil,
                to: url,
                progressHandler: progressHandler
            )
        }
    }

    nonisolated static func isFileLengthLimitFailure(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == AVFoundationErrorDomain,
           nsError.code == AVError.maximumFileSizeReached.rawValue {
            return true
        }
        guard let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError else {
            return false
        }
        return isFileLengthLimitFailure(underlying)
    }

    private func runExport(
        composition: AVComposition,
        videoComposition: AVVideoComposition?,
        audioMix: AVAudioMix?,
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
        session.audioMix = audioMix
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
                for await state in session.states(updateInterval: 0.2) {
                    if case .exporting(let progress) = state {
                        report(progress.fractionCompleted)
                    }
                }
            }
        }
        defer { progressTask?.cancel() }
        try await session.export(to: outputURL, as: fileType)
        progressHandler?(1)
        return outputURL
    }

    private func makeVideoComposition(
        for built: BuiltComposition,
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
                totalDuration: built.composition.duration.seconds
            )
            : nil
        return try await ColorVideoComposition.makeVideoComposition(
            for: built.composition,
            timeline: timeline,
            canvas: canvas,
            videoTransforms: built.videoTransforms,
            animationTool: overlayTool
        )
    }
}
