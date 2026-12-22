import Foundation

extension EditorViewModel {
    func loadExportHistory() async {
        do {
            var queue = ExportQueue(jobs: try await exportHistoryRepository.loadJobs())
            let didReconcile = queue.reconcileInterruptedJobs()
            editExportQueue { $0 = queue }
            if didReconcile {
                await persistExportQueue()
            }
        } catch {
            present(error)
        }
    }

    func enqueueExport(to url: URL, includeCaptions: Bool) async {
        let job = ExportJob(
            destinationURL: url,
            includeCaptions: includeCaptions,
            targetMegabytes: exportTargetMegabytes,
            range: effectiveExportRange,
            canvas: canvas,
            captionStyles: captionStyleSettings
        )
        editExportQueue { $0.enqueue(job) }
        await persistExportQueue()
        await runExportQueue()
    }

    func enqueueMotionGraphicsExport(to url: URL) async {
        guard !timeline.titles.isEmpty else {
            present(MotionGraphicsExportError.noTitles)
            return
        }
        let job = ExportJob(
            destinationURL: url,
            includeCaptions: false,
            targetMegabytes: 0,
            range: effectiveExportRange,
            canvas: canvas,
            captionStyles: captionStyleSettings,
            kind: .motionGraphicsAlpha
        )
        editExportQueue { $0.enqueue(job) }
        await persistExportQueue()
        await runExportQueue()
    }

    func retryExportJob(id: UUID) async {
        guard let job = exportQueue.job(id: id), job.canRetry else { return }
        let retry = exportQueue.makeRetry(of: job)
        editExportQueue { $0.enqueue(retry) }
        await persistExportQueue()
        await runExportQueue()
    }

    func cancelActiveExport() {
        runningExportQueueTask?.cancel()
    }

    func removeExportJob(id: UUID) async {
        guard let job = exportQueue.job(id: id), job.state != .running else { return }
        editExportQueue { $0.remove(id: id) }
        await persistExportQueue()
    }

    func clearFinishedExports() async {
        editExportQueue { $0.removeTerminalJobs() }
        await persistExportQueue()
    }

    private func runExportQueue() async {
        if let running = runningExportQueueTask {
            guard running.isCancelled else { return }
            await running.value
            if let current = runningExportQueueTask, current != running, !current.isCancelled {
                return
            }
        }
        let task = Task { await self.drainExportQueue() }
        let runID = beginExportQueueRun(task)
        await task.value
        endExportQueueRun(runID)
    }

    private func drainExportQueue() async {
        while !Task.isCancelled, let job = exportQueue.nextQueuedJob() {
            await runExportJob(job)
        }
    }

    private func runExportJob(_ job: ExportJob) async {
        editExportQueue { $0.update(id: job.id) { queued in
            queued.state = .running
            queued.progress = 0
        } }
        await persistExportQueue()
        setExportState(.exporting)
        do {
            let outputURL = try await runJob(
                job,
                progressHandler: { [weak self] progress in
                    self?.editExportQueue { $0.update(id: job.id) { $0.progress = min(max(progress, 0), 1) } }
                }
            )
            editExportQueue { $0.update(id: job.id) { finished in
                finished.state = .finished
                finished.progress = 1
                finished.outputURL = outputURL
            } }
            setExportState(.finished(outputURL))
            if job.kind == .video {
                reportIfExportMissedTarget(outputURL, target: ExportTarget(megabytes: job.targetMegabytes))
            }
        } catch {
            let wasCancelled = Task.isCancelled || error is CancellationError
            editExportQueue { $0.update(id: job.id) { failed in
                failed.state = wasCancelled ? .cancelled : .failed
                failed.errorMessage = wasCancelled ? nil : error.localizedDescription
            } }
            if wasCancelled {
                setExportState(.idle)
            } else {
                setExportState(.failed(error.localizedDescription))
                present(error)
            }
        }
        await persistExportQueue()
    }

    private func runJob(
        _ job: ExportJob,
        progressHandler: @escaping @MainActor @Sendable (Double) -> Void
    ) async throws -> URL {
        switch job.kind {
        case .video:
            return try await exportService.export(
                timeline: timeline,
                captions: job.includeCaptions ? captionCues : [],
                captionStyles: job.captionStyles,
                range: job.range,
                target: ExportTarget(megabytes: job.targetMegabytes),
                canvas: job.canvas,
                to: job.destinationURL,
                progressHandler: progressHandler
            )
        case .motionGraphicsAlpha:
            return try await motionGraphicsExportService.exportMotionGraphics(
                timeline: timeline.trimmed(to: job.range),
                canvas: job.canvas,
                to: job.destinationURL,
                progressHandler: progressHandler
            )
        }
    }

    private func persistExportQueue() async {
        do {
            try await exportHistoryRepository.saveJobs(exportQueue.jobs)
        } catch {
            present(error)
        }
    }
}
