import Foundation

nonisolated enum ExportJobState: String, Codable, Sendable {
    case queued
    case running
    case finished
    case failed
    case cancelled

    var title: String {
        switch self {
        case .queued: return "Queued"
        case .running: return "Exporting"
        case .finished: return "Finished"
        case .failed: return "Failed"
        case .cancelled: return "Cancelled"
        }
    }

    var isTerminal: Bool {
        self == .finished || self == .failed || self == .cancelled
    }
}

nonisolated struct ExportJob: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let destinationURL: URL
    let includeCaptions: Bool
    let targetMegabytes: Double
    let range: TimeRange?
    let canvas: CanvasSize
    let captionStyles: CaptionStyleSettings
    let createdAt: Date
    var state: ExportJobState
    var progress: Double
    var outputURL: URL?
    var errorMessage: String?

    init(
        id: UUID = UUID(),
        destinationURL: URL,
        includeCaptions: Bool,
        targetMegabytes: Double,
        range: TimeRange?,
        canvas: CanvasSize,
        captionStyles: CaptionStyleSettings,
        createdAt: Date = Date(),
        state: ExportJobState = .queued,
        progress: Double = 0,
        outputURL: URL? = nil,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.destinationURL = destinationURL
        self.includeCaptions = includeCaptions
        self.targetMegabytes = targetMegabytes
        self.range = range
        self.canvas = canvas
        self.captionStyles = captionStyles
        self.createdAt = createdAt
        self.state = state
        self.progress = progress
        self.outputURL = outputURL
        self.errorMessage = errorMessage
    }

    var displayName: String {
        destinationURL.deletingPathExtension().lastPathComponent
    }

    var canRetry: Bool {
        state == .failed || state == .cancelled
    }
}

nonisolated struct ExportQueue: Equatable, Sendable, Codable {
    static let maximumHistoryCount = 30

    private(set) var jobs: [ExportJob]

    init(jobs: [ExportJob] = []) {
        self.jobs = jobs
    }

    var newestFirst: [ExportJob] {
        jobs.reversed()
    }

    var hasActiveJob: Bool {
        jobs.contains { $0.state == .running }
    }

    func job(id: UUID) -> ExportJob? {
        jobs.first { $0.id == id }
    }

    func nextQueuedJob() -> ExportJob? {
        jobs.first { $0.state == .queued }
    }

    mutating func enqueue(_ job: ExportJob) {
        jobs.append(job)
        pruneHistory()
    }

    mutating func update(id: UUID, _ change: (inout ExportJob) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        change(&jobs[index])
    }

    mutating func remove(id: UUID) {
        jobs.removeAll { $0.id == id }
    }

    mutating func removeTerminalJobs() {
        jobs.removeAll { $0.state.isTerminal }
    }

    @discardableResult
    mutating func reconcileInterruptedJobs(
        reason: String = "The export was interrupted when the app closed."
    ) -> Bool {
        var didChange = false
        for index in jobs.indices where jobs[index].state == .running {
            jobs[index].state = .failed
            jobs[index].errorMessage = reason
            jobs[index].progress = 0
            didChange = true
        }
        return didChange
    }

    func makeRetry(of job: ExportJob, at date: Date = Date()) -> ExportJob {
        ExportJob(
            destinationURL: job.destinationURL,
            includeCaptions: job.includeCaptions,
            targetMegabytes: job.targetMegabytes,
            range: job.range,
            canvas: job.canvas,
            captionStyles: job.captionStyles,
            createdAt: date
        )
    }

    mutating func pruneHistory() {
        let terminalJobs = jobs.filter { $0.state.isTerminal }
        guard terminalJobs.count > Self.maximumHistoryCount else { return }
        let excessIDs = Set(
            terminalJobs
                .prefix(terminalJobs.count - Self.maximumHistoryCount)
                .map(\.id)
        )
        jobs.removeAll { excessIDs.contains($0.id) }
    }
}
