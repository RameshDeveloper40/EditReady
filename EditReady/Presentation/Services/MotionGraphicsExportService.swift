import Foundation

protocol MotionGraphicsExportService {
    func exportMotionGraphics(
        timeline: Timeline,
        canvas: CanvasSize,
        to url: URL,
        progressHandler: (@MainActor @Sendable (Double) -> Void)?
    ) async throws -> URL
}

extension MotionGraphicsExportService {
    func exportMotionGraphics(timeline: Timeline, canvas: CanvasSize, to url: URL) async throws -> URL {
        try await exportMotionGraphics(
            timeline: timeline,
            canvas: canvas,
            to: url,
            progressHandler: nil
        )
    }
}
