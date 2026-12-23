import AVFoundation
import Foundation
import Testing
@testable import EditReady

@MainActor
private final class MotionGraphicsProgressRecorder {
    var values: [Double] = []
}

@MainActor
private final class MotionGraphicsExportTaskHolder {
    var task: Task<URL, Error>?
}

@Suite("ProRes motion graphics export")
@MainActor
struct ProResMotionGraphicsExportServiceTests {
    private let canvas = CanvasSize(width: 160, height: 90)

    @Test func exportReportsProgressForEveryFrame() async throws {
        let title = MotionGraphicsTemplate(
            style: .title,
            headline: "Progress",
            timelineStart: 0,
            duration: 0.2
        )
        let requestedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let recorder = MotionGraphicsProgressRecorder()
        let writtenURL = try await ProResMotionGraphicsExportService().exportMotionGraphics(
            timeline: Timeline(titles: [title]),
            canvas: canvas,
            to: requestedURL,
            progressHandler: { recorder.values.append($0) }
        )
        defer { try? FileManager.default.removeItem(at: writtenURL) }

        let frameCount = Int((0.2 * Double(ProResMotionGraphicsExportService.frameRate)).rounded(.up))
        #expect(recorder.values.count >= frameCount)
        #expect(recorder.values.last == 1)
        #expect(recorder.values.allSatisfy { (0...1).contains($0) })
    }

    @Test func cancelledExportRemovesThePartialFile() async throws {
        let title = MotionGraphicsTemplate(
            style: .title,
            headline: "Cancel",
            timelineStart: 0,
            duration: 3
        )
        let requestedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let writtenURL = requestedURL.deletingPathExtension().appendingPathExtension("mov")
        defer { try? FileManager.default.removeItem(at: writtenURL) }
        let holder = MotionGraphicsExportTaskHolder()
        let exportTask = Task {
            try await ProResMotionGraphicsExportService().exportMotionGraphics(
                timeline: Timeline(titles: [title]),
                canvas: canvas,
                to: requestedURL,
                progressHandler: { _ in holder.task?.cancel() }
            )
        }
        holder.task = exportTask

        await #expect(throws: CancellationError.self) {
            _ = try await exportTask.value
        }

        #expect(!FileManager.default.fileExists(atPath: writtenURL.path))
    }

    @Test func zeroLengthTitleThrowsNoTitles() async throws {
        let json = """
        {"id":"\(UUID().uuidString)","style":"title","headline":"Zero","subheadline":"",\
        "accentColor":{"red":1,"green":0,"blue":0,"alpha":1},\
        "textColor":{"red":1,"green":1,"blue":1,"alpha":1},"timelineStart":0,"duration":0}
        """
        let title = try JSONDecoder().decode(MotionGraphicsTemplate.self, from: Data(json.utf8))
        #expect(title.duration == 0)

        await #expect(throws: MotionGraphicsExportError.noTitles) {
            try await ProResMotionGraphicsExportService().exportMotionGraphics(
                timeline: Timeline(titles: [title]),
                canvas: canvas,
                to: FileManager.default.temporaryDirectory.appendingPathComponent("Zero.mov")
            )
        }
    }

    @Test func exportFailsWhenTheOutputDirectoryIsMissing() async {
        let title = MotionGraphicsTemplate(
            style: .title,
            headline: "Nowhere",
            timelineStart: 0,
            duration: 0.2
        )
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        await #expect(throws: (any Error).self) {
            try await ProResMotionGraphicsExportService().exportMotionGraphics(
                timeline: Timeline(titles: [title]),
                canvas: canvas,
                to: missingDirectory.appendingPathComponent("out.mp4")
            )
        }
    }

    @Test func exportErrorDescriptionsExplainTheProblem() {
        #expect(
            MotionGraphicsExportError.noTitles.errorDescription
                == "Add motion graphics or titles to the timeline before exporting."
        )
        #expect(
            MotionGraphicsExportError.exportUnavailable.errorDescription
                == "Motion graphics export is unavailable on this Mac."
        )
        #expect(
            MotionGraphicsExportError.frameRenderFailed.errorDescription
                == "A motion graphics frame could not be rendered."
        )
    }
}
