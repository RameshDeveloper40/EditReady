import AppKit
import SwiftUI

struct ExportQueueView: View {
    let viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    private var jobs: [ExportJob] {
        viewModel.exportQueue.newestFirst
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if jobs.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(jobs) { job in
                            jobRow(job)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            footer
        }
        .padding(18)
        .frame(width: 540, height: 440)
        .background(ColorPalette.panelBackground)
    }

    private var header: some View {
        HStack {
            Label("Export Queue", systemImage: "square.and.arrow.up.on.square")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("exportQueue.done")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 24))
                .foregroundStyle(ColorPalette.textSecondary)
                .accessibilityHidden(true)
            Text("No exports yet")
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textSecondary)
            Text("Exported videos appear here with their status and history.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func jobRow(_ job: ExportJob) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: iconName(for: job.state))
                    .foregroundStyle(iconColor(for: job.state))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(job.displayName)
                        .font(Typography.body())
                        .foregroundStyle(ColorPalette.textPrimary)
                        .lineLimit(1)
                    Text(subtitle(for: job))
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                rowActions(job)
            }
            if job.state == .running {
                ProgressView(value: job.progress)
                    .tint(ColorPalette.accent)
                    .accessibilityValue("\(Int(job.progress * 100)) percent")
            }
            if let errorMessage = job.errorMessage {
                Text(errorMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.playhead)
                    .lineLimit(2)
            }
        }
        .padding(10)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
        .accessibilityIdentifier("exportQueue.job.\(job.id.uuidString)")
    }

    @ViewBuilder
    private func rowActions(_ job: ExportJob) -> some View {
        if job.state == .running {
            Button("Cancel", systemImage: "xmark") { viewModel.cancelActiveExport() }
                .labelStyle(.iconOnly)
                .buttonStyle(EditorButtonStyle())
                .help("Cancel this export")
        }
        if job.canRetry {
            Button("Retry", systemImage: "arrow.clockwise") {
                Task { await viewModel.retryExportJob(id: job.id) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Retry with the same settings")
            .accessibilityIdentifier("exportQueue.retry")
        }
        if job.state == .finished, let outputURL = job.outputURL {
            Button("Reveal", systemImage: "folder") {
                NSWorkspace.shared.activateFileViewerSelecting([outputURL])
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Reveal in Finder")
            .accessibilityIdentifier("exportQueue.reveal")
        }
        if job.state.isTerminal {
            Button("Remove", systemImage: "trash") {
                Task { await viewModel.removeExportJob(id: job.id) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Remove from history")
        }
    }

    private var footer: some View {
        HStack {
            Button("Clear Finished") {
                Task { await viewModel.clearFinishedExports() }
            }
            .buttonStyle(EditorButtonStyle())
            .disabled(!jobs.contains { $0.state.isTerminal })
            .accessibilityIdentifier("exportQueue.clearFinished")
            Spacer()
            Text("\(jobs.filter { $0.state == .queued }.count) queued")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
        }
    }

    private func subtitle(for job: ExportJob) -> String {
        var parts = [job.state.title]
        switch job.kind {
        case .video:
            parts.append(ExportTarget(megabytes: job.targetMegabytes).label)
        case .motionGraphicsAlpha:
            parts.append(job.kind.title)
        }
        if let range = job.range {
            parts.append("In/Out \(range.start.shortClockLabel)-\(range.end.shortClockLabel)")
        }
        parts.append("\(job.canvas.width)×\(job.canvas.height)")
        return parts.joined(separator: " · ")
    }

    private func iconName(for state: ExportJobState) -> String {
        switch state {
        case .queued: return "clock"
        case .running: return "arrow.triangle.2.circlepath"
        case .finished: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .cancelled: return "xmark.circle"
        }
    }

    private func iconColor(for state: ExportJobState) -> Color {
        switch state {
        case .queued: return ColorPalette.textSecondary
        case .running: return ColorPalette.accent
        case .finished: return ColorPalette.accent
        case .failed: return ColorPalette.playhead
        case .cancelled: return ColorPalette.textSecondary
        }
    }
}
