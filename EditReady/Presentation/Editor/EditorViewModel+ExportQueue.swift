import Foundation

extension EditorViewModel {
    func loadExportHistory() async {
        do {
            let jobs = try await exportHistoryRepository.loadJobs()
            editExportQueue { $0 = ExportQueue(jobs: jobs) }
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
        if let runningExportQueueTask, !runningExportQueueTask.isCancelled {
            return
        }
        let task = Task { await self.drainExportQueue() }
        setExportQueueTask(task)
        await task.value
        setExportQueueTask(nil)
    }

    private func drainExportQueue() async {
        while let job = exportQueue.nextQueuedJob() {
            await runExportJob(job)
            if Task.isCancelled { return }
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
            let outputURL = try await exportService.export(
                timeline: timeline,
                captions: job.includeCaptions ? captionCues : [],
                captionStyles: job.captionStyles,
                range: job.range,
                target: ExportTarget(megabytes: job.targetMegabytes),
                canvas: job.canvas,
                to: job.destinationURL
            ) { [weak self] progress in
                self?.editExportQueue { $0.update(id: job.id) { $0.progress = min(max(progress, 0), 1) } }
            }
            editExportQueue { $0.update(id: job.id) { finished in
                finished.state = .finished
                finished.progress = 1
                finished.outputURL = outputURL
            } }
            setExportState(.finished(outputURL))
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

    private func persistExportQueue() async {
        do {
            try await exportHistoryRepository.saveJobs(exportQueue.jobs)
        } catch {
            present(error)
        }
    }
}
