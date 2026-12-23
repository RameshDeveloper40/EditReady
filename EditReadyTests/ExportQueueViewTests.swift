import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Export queue view")
@MainActor
struct ExportQueueViewTests {
    private func makeJob(
        name: String = "Edit.mp4",
        state: ExportJobState = .queued,
        progress: Double = 0,
        outputURL: URL? = nil,
        errorMessage: String? = nil,
        kind: ExportKind = .video,
        targetMegabytes: Double = 0,
        range: TimeRange? = nil
    ) -> ExportJob {
        ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/\(name)"),
            includeCaptions: false,
            targetMegabytes: targetMegabytes,
            range: range,
            canvas: .defaultCanvas,
            captionStyles: CaptionStyleSettings(),
            kind: kind,
            state: state,
            progress: progress,
            outputURL: outputURL,
            errorMessage: errorMessage
        )
    }

    private func render(jobs: [ExportJob]) async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        viewModel.editExportQueue { queue in
            for job in jobs {
                queue.enqueue(job)
            }
        }

        ViewHost.render(
            ExportQueueView(viewModel: viewModel),
            size: CGSize(width: 540, height: 440)
        )

        viewModel.tearDown()
    }

    @Test func rendersEmptyQueue() async {
        await render(jobs: [])
    }

    @Test(arguments: [ExportJobState.queued, .running, .finished, .failed, .cancelled])
    func rendersJobState(state: ExportJobState) async {
        let job = makeJob(
            name: "\(state.rawValue).mp4",
            state: state,
            progress: state == .running ? 0.4 : (state == .finished ? 1 : 0),
            outputURL: state == .finished ? URL(fileURLWithPath: "/tmp/finished.mp4") : nil,
            errorMessage: state == .failed ? "The export failed." : nil
        )

        await render(jobs: [job])
    }

    @Test func rendersMotionGraphicsJobWithRangeAndTarget() async {
        await render(jobs: [
            makeJob(
                name: "Titles.mov",
                kind: .motionGraphicsAlpha,
                targetMegabytes: 50,
                range: TimeRange(start: 1, duration: 2)
            )
        ])
    }

    @Test func rendersQueueWithEveryStateAtOnce() async {
        await render(jobs: [
            makeJob(name: "Queued.mp4", state: .queued),
            makeJob(name: "Running.mp4", state: .running, progress: 0.65),
            makeJob(
                name: "Finished.mp4",
                state: .finished,
                progress: 1,
                outputURL: URL(fileURLWithPath: "/tmp/Finished.mp4")
            ),
            makeJob(name: "Failed.mp4", state: .failed, errorMessage: "Disk full."),
            makeJob(name: "Cancelled.mp4", state: .cancelled)
        ])
    }

    @Test func rendersFailedJobWithRetryAndLongError() async {
        await render(jobs: [
            makeJob(
                name: "Retry me.mp4",
                state: .failed,
                errorMessage: "A very long export error message that wraps onto the second line and is truncated after it."
            )
        ])
    }
}

extension ExportQueueViewTests {
}
