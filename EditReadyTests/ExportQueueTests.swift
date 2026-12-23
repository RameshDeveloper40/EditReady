import Foundation
import Testing
@testable import EditReady

@MainActor
final class StubExportHistoryRepository: ExportHistoryRepository {
    var jobs: [ExportJob] = []
    var loadError: Error?
    var saveError: Error?

    @MainActor
    func loadJobs() async throws -> [ExportJob] {
        if let loadError { throw loadError }
        return jobs
    }

    @MainActor
    func saveJobs(_ jobs: [ExportJob]) async throws {
        if let saveError { throw saveError }
        self.jobs = jobs
    }
}

private struct QueueTestFailure: LocalizedError {
    var errorDescription: String? { "Queue test failure" }
}

@Suite("Export queue model")
struct ExportQueueModelTests {
    private func makeJob(createdAt: Date = Date()) -> ExportJob {
        ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Edit.mp4"),
            includeCaptions: true,
            targetMegabytes: 50,
            range: TimeRange(start: 1, duration: 2),
            canvas: CanvasPreset.portrait9x16.canvasSize,
            captionStyles: CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .bold)),
            createdAt: createdAt
        )
    }

    @Test @MainActor func historyLoadFailureIsReported() async {
        let harness = TestHarness()
        harness.exportHistoryRepository.loadError = QueueTestFailure()
        let viewModel = harness.makeViewModel()

        await viewModel.loadExportHistory()

        #expect(viewModel.errorMessage == "Queue test failure")
        viewModel.tearDown()
    }

    @Test func nextQueuedJobFollowsEnqueueOrder() {
        var queue = ExportQueue()
        let first = makeJob()
        let second = makeJob()
        queue.enqueue(first)
        queue.enqueue(second)

        #expect(queue.nextQueuedJob() == first)
        queue.update(id: first.id) { $0.state = .finished }
        #expect(queue.nextQueuedJob() == second)
    }

    @Test func retryReusesSettingsWithFreshIdentity() {
        var queue = ExportQueue()
        let failedJob = makeJob()
        queue.enqueue(failedJob)
        queue.update(id: failedJob.id) { $0.state = .failed }

        let retry = queue.makeRetry(of: failedJob, at: Date(timeIntervalSince1970: 100))

        #expect(retry.id != failedJob.id)
        #expect(retry.destinationURL == failedJob.destinationURL)
        #expect(retry.includeCaptions == failedJob.includeCaptions)
        #expect(retry.targetMegabytes == failedJob.targetMegabytes)
        #expect(retry.range == failedJob.range)
        #expect(retry.canvas == failedJob.canvas)
        #expect(retry.captionStyles == failedJob.captionStyles)
        #expect(retry.state == .queued)
        #expect(retry.progress == 0)
    }

    @Test func pruningKeepsNewestHistoryAndAllPendingJobs() {
        var queue = ExportQueue()
        for index in 0..<(ExportQueue.maximumHistoryCount + 5) {
            let job = makeJob(createdAt: Date(timeIntervalSince1970: Double(index)))
            queue.enqueue(job)
            queue.update(id: job.id) { $0.state = .finished }
        }
        let pendingJob = makeJob(createdAt: Date(timeIntervalSince1970: 0))
        queue.enqueue(pendingJob)

        #expect(queue.jobs.filter { $0.state.isTerminal }.count == ExportQueue.maximumHistoryCount)
        #expect(queue.job(id: pendingJob.id) != nil)
        #expect(queue.nextQueuedJob() == pendingJob)
    }

    @Test func removeTerminalJobsKeepsQueuedAndRunning() {
        var queue = ExportQueue()
        let finished = makeJob()
        let running = makeJob()
        let queued = makeJob()
        queue.enqueue(finished)
        queue.enqueue(running)
        queue.enqueue(queued)
        queue.update(id: finished.id) { $0.state = .finished }
        queue.update(id: running.id) { $0.state = .running }

        queue.removeTerminalJobs()

        #expect(queue.jobs.map(\.id) == [running.id, queued.id])
    }

    @Test func reconcileMarksInterruptedRunningJobsFailed() {
        var queue = ExportQueue()
        let running = makeJob()
        let queued = makeJob()
        let finished = makeJob()
        queue.enqueue(running)
        queue.enqueue(queued)
        queue.enqueue(finished)
        queue.update(id: running.id) { $0.state = .running; $0.progress = 0.5 }
        queue.update(id: finished.id) { $0.state = .finished }

        let didReconcile = queue.reconcileInterruptedJobs()

        #expect(didReconcile)
        #expect(queue.job(id: running.id)?.state == .failed)
        #expect(queue.job(id: running.id)?.errorMessage == "The export was interrupted when the app closed.")
        #expect(queue.job(id: running.id)?.progress == 0)
        #expect(queue.job(id: queued.id)?.state == .queued)
        #expect(queue.job(id: finished.id)?.state == .finished)
        let didReconcileAgain = queue.reconcileInterruptedJobs()
        #expect(!didReconcileAgain)
    }

    @Test func queueRoundTripsThroughJSON() throws {
        var queue = ExportQueue()
        queue.enqueue(makeJob())
        let data = try JSONEncoder().encode(queue)
        let decoded = try JSONDecoder().decode(ExportQueue.self, from: data)
        #expect(decoded == queue)
    }
}

@Suite("Export history persistence")
@MainActor
struct ExportHistoryPersistenceTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "export-history-tests-\(UUID().uuidString)")!
    }

    @Test func jobsRoundTripThroughUserDefaults() async throws {
        let defaults = makeDefaults()
        let repository = UserDefaultsExportHistoryRepository(defaults: defaults)
        #expect(try await repository.loadJobs().isEmpty)

        var job = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Edit.mp4"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: .defaultCanvas,
            captionStyles: CaptionStyleSettings()
        )
        job.state = .finished
        job.outputURL = URL(fileURLWithPath: "/tmp/Edit.mp4")
        try await repository.saveJobs([job])

        #expect(try await UserDefaultsExportHistoryRepository(defaults: defaults).loadJobs() == [job])
    }

    @Test func corruptHistoryThrowsDescriptiveError() async {
        let defaults = makeDefaults()
        defaults.set(Data("not json".utf8), forKey: "editor.exportHistory")
        let repository = UserDefaultsExportHistoryRepository(defaults: defaults)
        await #expect(throws: ExportHistoryError.self) {
            try await repository.loadJobs()
        }
    }
}

@Suite("Export queue editor flow")
@MainActor
struct ExportQueueEditorFlowTests {
    private func makeViewModel(_ harness: TestHarness) -> EditorViewModel {
        let viewModel = harness.makeViewModel()
        return viewModel
    }

    @Test func enqueueRunsJobAndMarksFinished() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        let destination = URL(fileURLWithPath: "/tmp/Edit.mp4")

        await viewModel.enqueueExport(to: destination, includeCaptions: false)

        let job = viewModel.exportQueue.jobs.first
        #expect(job?.state == .finished)
        #expect(job?.progress == 1)
        #expect(job?.destinationURL == destination)
        #expect(viewModel.exportState == .finished(harness.exportService.exportedURLs.last!))
        #expect(harness.exportHistoryRepository.jobs.count == 1)
        viewModel.tearDown()
    }

    @Test func queuedJobsRunInOrder() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        let first = URL(fileURLWithPath: "/tmp/First.mp4")
        let second = URL(fileURLWithPath: "/tmp/Second.mp4")

        await viewModel.enqueueExport(to: first, includeCaptions: false)
        await viewModel.enqueueExport(to: second, includeCaptions: true)

        #expect(harness.exportService.exportedURLs == [first, second])
        #expect(viewModel.exportQueue.jobs.allSatisfy { $0.state == .finished })
        viewModel.tearDown()
    }

    @Test func failedJobRetriesWithSameSettings() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        harness.exportService.error = QueueTestFailure()
        let destination = URL(fileURLWithPath: "/tmp/Fails.mp4")

        await viewModel.enqueueExport(to: destination, includeCaptions: true)
        let failedJob = viewModel.exportQueue.jobs.first
        #expect(failedJob?.state == .failed)
        #expect(failedJob?.errorMessage == "Queue test failure")

        harness.exportService.error = nil
        await viewModel.retryExportJob(id: failedJob!.id)

        let retriedJob = viewModel.exportQueue.jobs.last
        #expect(retriedJob?.state == .finished)
        #expect(retriedJob?.destinationURL == destination)
        #expect(retriedJob?.includeCaptions == true)
        #expect(harness.exportService.exportedURLs == [destination])
        viewModel.tearDown()
    }

    @Test func cancellingRunningJobMarksItCancelled() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        harness.exportService.holdUntilCancelled = true

        let run = Task {
            await viewModel.enqueueExport(
                to: URL(fileURLWithPath: "/tmp/Slow.mp4"),
                includeCaptions: false
            )
        }
        for _ in 0..<1000 where !viewModel.exportQueue.hasActiveJob {
            await Task.yield()
        }

        viewModel.cancelActiveExport()
        await run.value

        #expect(viewModel.exportQueue.jobs.first?.state == .cancelled)
        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }

    @Test func cancelExportCancelsRunningQueuedExport() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        harness.exportService.holdUntilCancelled = true

        let run = Task {
            await viewModel.enqueueExport(
                to: URL(fileURLWithPath: "/tmp/Slow.mp4"),
                includeCaptions: false
            )
        }
        for _ in 0..<1000 where !viewModel.exportQueue.hasActiveJob {
            await Task.yield()
        }

        viewModel.cancelExport()
        await run.value

        #expect(viewModel.exportQueue.jobs.first?.state == .cancelled)
        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }

    @Test func finishedExportStateResetsAfterDelay() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        viewModel.exportFinishedResetDelay = .milliseconds(20)

        await viewModel.enqueueExport(
            to: URL(fileURLWithPath: "/tmp/Reset.mp4"),
            includeCaptions: false
        )

        #expect(viewModel.exportState == .finished(harness.exportService.exportedURLs.last!))
        try? await Task.sleep(for: .milliseconds(200))
        #expect(viewModel.exportState == .idle)
        viewModel.tearDown()
    }

    @Test func interruptedRunningJobIsReconciledOnLoad() async {
        let harness = TestHarness()
        let running = ExportJob(
            destinationURL: URL(fileURLWithPath: "/tmp/Stuck.mp4"),
            includeCaptions: false,
            targetMegabytes: 0,
            range: nil,
            canvas: .defaultCanvas,
            captionStyles: CaptionStyleSettings(),
            state: .running,
            progress: 0.4
        )
        harness.exportHistoryRepository.jobs = [running]
        let viewModel = makeViewModel(harness)

        await viewModel.load()

        let reconciled = viewModel.exportQueue.job(id: running.id)
        #expect(reconciled?.state == .failed)
        #expect(reconciled?.errorMessage == "The export was interrupted when the app closed.")
        #expect(harness.exportHistoryRepository.jobs.first?.state == .failed)

        await viewModel.retryExportJob(id: running.id)
        #expect(viewModel.exportQueue.jobs.last?.state == .finished)
        viewModel.tearDown()
    }

    @Test func cancellationDoesNotClobberNewQueueDrain() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        harness.exportService.holdUntilCancelled = true

        let firstRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/Slow.mp4"), includeCaptions: false)
        }
        for _ in 0..<1000 where !viewModel.exportQueue.hasActiveJob {
            await Task.yield()
        }
        viewModel.cancelActiveExport()

        let secondRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/Second.mp4"), includeCaptions: false)
        }
        try? await Task.sleep(for: .milliseconds(150))
        let thirdRun = Task {
            await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/Third.mp4"), includeCaptions: false)
        }
        try? await Task.sleep(for: .milliseconds(150))

        #expect(harness.exportService.maxConcurrentExports == 1)

        viewModel.cancelActiveExport()
        await firstRun.value
        await secondRun.value
        await thirdRun.value
        viewModel.tearDown()
    }

    @Test func historyLoadsIntoLaterViewModel() async {
        let harness = TestHarness()
        let firstViewModel = harness.makeViewModel()
        await firstViewModel.load()
        await firstViewModel.enqueueExport(
            to: URL(fileURLWithPath: "/tmp/Kept.mp4"),
            includeCaptions: false
        )

        let secondViewModel = harness.makeViewModel()
        await secondViewModel.load()

        #expect(secondViewModel.exportQueue.jobs.count == 1)
        #expect(secondViewModel.exportQueue.jobs.first?.state == .finished)
        firstViewModel.tearDown()
        secondViewModel.tearDown()
    }

    @Test func removingAndClearingHistory() async {
        let harness = TestHarness()
        let viewModel = makeViewModel(harness)
        await viewModel.load()
        await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/A.mp4"), includeCaptions: false)
        await viewModel.enqueueExport(to: URL(fileURLWithPath: "/tmp/B.mp4"), includeCaptions: false)
        let firstID = viewModel.exportQueue.jobs.first!.id

        await viewModel.removeExportJob(id: firstID)
        #expect(viewModel.exportQueue.jobs.count == 1)

        await viewModel.clearFinishedExports()
        #expect(viewModel.exportQueue.jobs.isEmpty)
        #expect(harness.exportHistoryRepository.jobs.isEmpty)
        viewModel.tearDown()
    }
}
