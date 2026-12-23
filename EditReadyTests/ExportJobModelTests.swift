import Foundation
import Testing
@testable import EditReady

@Suite("Export job model")
struct ExportJobModelTests {
    private func makeJob(state: ExportJobState = .queued) -> ExportJob {
        ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/My Export.mp4"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: .defaultCanvas,
            captionStyles: CaptionStyleSettings(),
            state: state
        )
    }

    @Test func stateTitlesAndTerminalFlags() {
        #expect(ExportJobState.queued.title == "Queued")
        #expect(ExportJobState.running.title == "Exporting")
        #expect(ExportJobState.finished.title == "Finished")
        #expect(ExportJobState.failed.title == "Failed")
        #expect(ExportJobState.cancelled.title == "Cancelled")

        #expect(!ExportJobState.queued.isTerminal)
        #expect(!ExportJobState.running.isTerminal)
        #expect(ExportJobState.finished.isTerminal)
        #expect(ExportJobState.failed.isTerminal)
        #expect(ExportJobState.cancelled.isTerminal)
    }

    @Test func kindTitles() {
        #expect(ExportKind.video.title == "Video")
        #expect(ExportKind.motionGraphicsAlpha.title == "Motion graphics (alpha)")
    }

    @Test func displayNameDropsTheExtension() {
        #expect(makeJob().displayName == "My Export")
    }

    @Test func canRetryOnlyAfterFailureOrCancellation() {
        #expect(!makeJob(state: .queued).canRetry)
        #expect(!makeJob(state: .running).canRetry)
        #expect(!makeJob(state: .finished).canRetry)
        #expect(makeJob(state: .failed).canRetry)
        #expect(makeJob(state: .cancelled).canRetry)
    }

    @Test func queueAccessorsTrackOrderAndActivity() {
        var queue = ExportQueue()
        let first = makeJob()
        let second = makeJob()
        queue.enqueue(first)
        queue.enqueue(second)

        #expect(queue.newestFirst == [second, first])
        #expect(!queue.hasActiveJob)
        #expect(queue.job(id: UUID()) == nil)

        queue.update(id: first.id) { $0.state = .running }
        #expect(queue.hasActiveJob)
        queue.update(id: UUID()) { _ in }
        #expect(queue.jobs.count == 2)

        queue.remove(id: first.id)
        #expect(queue.jobs == [second])
    }

    @Test func progressOutputAndErrorRoundTripThroughJSON() throws {
        var job = makeJob(state: .finished)
        job.progress = 1
        job.outputURL = URL(fileURLWithPath: "/tmp/My Export.mp4")
        job.errorMessage = "note"

        let decoded = try JSONDecoder().decode(ExportJob.self, from: JSONEncoder().encode(job))

        #expect(decoded == job)
    }

    @Test func queueCanBeInitializedWithExistingJobs() {
        let jobs = [makeJob(), makeJob(state: .finished)]

        #expect(ExportQueue(jobs: jobs).jobs == jobs)
    }
}
