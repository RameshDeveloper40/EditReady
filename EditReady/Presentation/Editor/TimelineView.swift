import SwiftUI

struct TimelineView: View {
    static let basePixelsPerSecond = 60.0
    private static let rulerHeight = 26.0
    private static let laneHeight = 80.0

    let viewModel: EditorViewModel

    @State private var zoom: Double = 1
    @State private var playheadDragStart: Double?

    private var pixelsPerSecond: Double {
        Self.basePixelsPerSecond * zoom
    }

    var body: some View {
        VStack(spacing: 0) {
            timelineHeader
            ScrollView(.horizontal) {
                content
                    .frame(
                        width: max(viewModel.timeline.duration, 8) * pixelsPerSecond,
                        alignment: .leading
                    )
            }
            .scrollIndicators(.hidden)
        }
        .background(ColorPalette.panelBackground)
    }

    private var timelineHeader: some View {
        HStack(spacing: 8) {
            Text("TIMELINE")
                .font(Typography.sectionHeader())
                .tracking(0.8)
                .foregroundStyle(ColorPalette.textSecondary)
            Spacer()
            Text("\(Int(zoom * 100))%")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
                .monospacedDigit()
            Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                zoom = max(0.5, zoom - 0.25)
            }
            .keyboardShortcut("-", modifiers: [.command])
            .help("Zoom out (⌘-)")
            Button("Zoom In", systemImage: "plus.magnifyingglass") {
                zoom = min(3, zoom + 0.25)
            }
            .keyboardShortcut("=", modifiers: [.command])
            .help("Zoom in (⌘=)")
            Button("Split", systemImage: "scissors") { Task { await viewModel.splitAtPlayhead() } }
                .disabled(!viewModel.canSplitAtPlayhead)
                .keyboardShortcut("b", modifiers: [.command])
                .help("Split at playhead (⌘B)")
            Button("Move Left", systemImage: "arrow.left") { Task { await viewModel.moveSelectedClip(offset: -1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: -1))
                .help("Move selected clip left")
            Button("Move Right", systemImage: "arrow.right") { Task { await viewModel.moveSelectedClip(offset: 1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: 1))
                .help("Move selected clip right")
            Button("Delete", systemImage: "trash") { Task { await viewModel.deleteSelectedClip() } }
                .disabled(viewModel.selectedClipID == nil)
                .keyboardShortcut(.delete, modifiers: [.command])
                .help("Delete selected clip (⌘⌫)")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(EditorButtonStyle())
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(ColorPalette.surfaceBackground)
    }

    private var content: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 0) {
                TimelineRuler(
                    duration: max(viewModel.timeline.duration, 8),
                    pixelsPerSecond: pixelsPerSecond
                )
                .frame(height: Self.rulerHeight)
                clipsLane
                    .frame(height: Self.laneHeight, alignment: .top)
            }
            playhead
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                viewModel.seek(to: value.location.x / pixelsPerSecond)
            }
        )
    }

    private var clipsLane: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.timeline.clips) { clip in
                TimelineClipView(
                    clip: clip,
                    name: name(for: clip),
                    pixelsPerSecond: pixelsPerSecond,
                    isSelected: viewModel.selectedClipID == clip.id,
                    onSelect: { viewModel.selectedClipID = clip.id },
                    onTrim: { edge, delta in
                        viewModel.trimClip(id: clip.id, edge: edge, by: delta)
                    },
                    onTrimEnded: { Task { await viewModel.commitTrim() } },
                    onDelete: { Task { await viewModel.deleteClip(id: clip.id) } },
                    onMove: { offset in Task { await viewModel.moveClip(id: clip.id, offset: offset) } }
                )
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .leading) {
            if viewModel.timeline.isEmpty {
                Text("Add media from the Media panel to start your edit.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .padding(.leading, 12)
                    .padding(.top, 12)
            }
        }
    }

    private var playhead: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(ColorPalette.playhead)
                .frame(width: 2)
            Circle()
                .fill(ColorPalette.playhead)
                .frame(width: 10, height: 10)
        }
        .frame(width: 12, height: Self.rulerHeight + Self.laneHeight)
        .offset(x: viewModel.playheadSeconds * pixelsPerSecond - 5)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if playheadDragStart == nil {
                        playheadDragStart = viewModel.playheadSeconds
                    }
                    guard let start = playheadDragStart else { return }
                    viewModel.seek(to: start + value.translation.width / pixelsPerSecond)
                }
                .onEnded { _ in playheadDragStart = nil }
        )
    }

    private func name(for clip: TimelineClip) -> String {
        viewModel.assets.first { $0.id == clip.assetID }?.name ?? "Clip"
    }
}

private struct TimelineRuler: View {
    let duration: Double
    let pixelsPerSecond: Double

    var body: some View {
        Canvas { context, size in
            let step = tickStep
            var tick = 0.0
            while tick <= duration {
                let x = tick * pixelsPerSecond
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height - 6))
                path.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(path, with: .color(ColorPalette.border), lineWidth: 1)
                let label = Text(tick.shortClockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                context.draw(label, at: CGPoint(x: x + 3, y: 4), anchor: .leading)
                tick += step
            }
            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: size.height - 0.5))
            baseline.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
            context.stroke(baseline, with: .color(ColorPalette.border), lineWidth: 1)
        }
        .background(ColorPalette.panelBackground)
    }

    private var tickStep: Double {
        let candidates: [Double] = [1, 2, 5, 10, 15, 30, 60, 120]
        return candidates.first { $0 * pixelsPerSecond >= 50 } ?? 120
    }
}

private struct TimelineClipView: View {
    let clip: TimelineClip
    let name: String
    let pixelsPerSecond: Double
    let isSelected: Bool
    let onSelect: () -> Void
    let onTrim: (TimelineClipEdge, Double) -> Void
    let onTrimEnded: () -> Void
    let onDelete: () -> Void
    let onMove: (Int) -> Void

    @State private var lastTranslation: Double = 0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? ColorPalette.clipSelected : ColorPalette.clipFill)
            VStack(spacing: 2) {
                Text(name)
                    .font(Typography.body())
                    .lineLimit(1)
                    .foregroundStyle(ColorPalette.textPrimary)
                Text(clip.duration.clockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            .padding(.horizontal, 12)
            HStack(spacing: 0) {
                trimHandle(edge: .leading)
                Spacer()
                trimHandle(edge: .trailing)
            }
        }
        .frame(width: clip.duration * pixelsPerSecond, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isSelected ? ColorPalette.accent : ColorPalette.border, lineWidth: isSelected ? 2 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Move Left") { onMove(-1) }
            Button("Move Right") { onMove(1) }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }

    private func trimHandle(edge: TimelineClipEdge) -> some View {
        Rectangle()
            .fill(ColorPalette.textSecondary.opacity(0.25))
            .frame(width: 7)
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let seconds = value.translation.width / pixelsPerSecond
                        onTrim(edge, seconds - lastTranslation)
                        lastTranslation = seconds
                    }
                    .onEnded { _ in
                        lastTranslation = 0
                        onTrimEnded()
                    }
            )
    }
}
