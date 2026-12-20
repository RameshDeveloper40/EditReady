import SwiftUI

struct TimelineView: View {
    static let basePixelsPerSecond = 60.0
    private static let rulerHeight = 26.0
    private static let titleLaneHeight = 34.0
    private static let videoLaneHeight = 80.0
    private static let audioLaneHeight = 56.0
    private static let gutterWidth = 56.0

    let viewModel: EditorViewModel

    @State private var zoom: Double = 1
    @State private var playheadDragStart: Double?

    private var pixelsPerSecond: Double {
        Self.basePixelsPerSecond * zoom
    }

    private var secondsWidth: Double {
        max(viewModel.timeline.duration, 8) * pixelsPerSecond
    }

    private var contentWidth: Double {
        Self.gutterWidth + secondsWidth
    }

    private var contentHeight: Double {
        Self.rulerHeight
            + Self.titleLaneHeight
            + Self.videoLaneHeight
            + Double(viewModel.timeline.audioTracks.count) * Self.audioLaneHeight
    }

    var body: some View {
        VStack(spacing: 0) {
            timelineHeader
            ScrollView([.horizontal, .vertical]) {
                content
                    .frame(width: contentWidth, height: contentHeight, alignment: .topLeading)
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
                .accessibilityIdentifier("timeline.zoomLabel")
            Button("Zoom Out", systemImage: "minus.magnifyingglass") {
                zoom = max(0.5, zoom - 0.25)
            }
            .keyboardShortcut(for: .zoomOut, in: viewModel)
            .help("Zoom out (\(viewModel.shortcutBinding(for: .zoomOut).displayName))")
            .accessibilityIdentifier("timeline.zoomOut")
            Button("Zoom In", systemImage: "plus.magnifyingglass") {
                zoom = min(3, zoom + 0.25)
            }
            .keyboardShortcut(for: .zoomIn, in: viewModel)
            .help("Zoom in (\(viewModel.shortcutBinding(for: .zoomIn).displayName))")
            .accessibilityIdentifier("timeline.zoomIn")
            Button("Add Audio Track", systemImage: "waveform.badge.plus") {
                Task { await viewModel.addAudioTrack() }
            }
            .help("Add an audio track")
            .accessibilityIdentifier("timeline.addAudioTrack")
            Button("Mark In", systemImage: "inset.filled.rectangle.and.person.filled") {
                Task { await viewModel.markInAtPlayhead() }
            }
            .disabled(viewModel.timeline.duration <= 0)
            .help("Mark the export range start at the playhead")
            .accessibilityIdentifier("timeline.markIn")
            Button("Mark Out", systemImage: "rectangle.inset.filled") {
                Task { await viewModel.markOutAtPlayhead() }
            }
            .disabled(viewModel.timeline.duration <= 0)
            .help("Mark the export range end at the playhead")
            .accessibilityIdentifier("timeline.markOut")
            Button("Clear Range", systemImage: "xmark.rectangle") {
                Task { await viewModel.clearExportRange() }
            }
            .disabled(viewModel.exportRange.inPoint == nil && viewModel.exportRange.outPoint == nil)
            .help("Clear the export range")
            .accessibilityIdentifier("timeline.clearRange")
            Button("Detect Scenes", systemImage: "rectangle.split.3x1") {
                Task { await viewModel.detectScenesForSelectedClip() }
            }
            .disabled(viewModel.selectedClipID == nil)
            .help("Detect scene changes in the selected clip and split it")
            .accessibilityIdentifier("timeline.detectScenes")
            Button("Split", systemImage: "scissors") { Task { await viewModel.splitAtPlayhead() } }
                .disabled(!viewModel.canSplitAtPlayhead)
                .keyboardShortcut(for: .split, in: viewModel)
                .help("Split at playhead (\(viewModel.shortcutBinding(for: .split).displayName))")
                .accessibilityIdentifier("timeline.split")
            Button("Move Left", systemImage: "arrow.left") { Task { await viewModel.moveSelectedClip(offset: -1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: -1))
                .help("Move selected clip left")
            Button("Move Right", systemImage: "arrow.right") { Task { await viewModel.moveSelectedClip(offset: 1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: 1))
                .help("Move selected clip right")
            Button("Delete", systemImage: "trash") { Task { await viewModel.deleteSelectedClip() } }
                .disabled(
                    viewModel.selectedClipID == nil
                        && viewModel.selectedAudioClipID == nil
                        && viewModel.selectedTitleID == nil
                )
                .keyboardShortcut(for: .deleteSelection, in: viewModel)
                .help("Delete selected clip (\(viewModel.shortcutBinding(for: .deleteSelection).displayName))")
                .accessibilityIdentifier("timeline.delete")
            Menu {
                ForEach(MotionGraphicsStyle.allCases) { style in
                    Button(style.displayName) {
                        Task { await viewModel.addTitle(style: style) }
                    }
                }
            } label: {
                Label("Add Title", systemImage: "textformat")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Add a title at the playhead")
            .accessibilityIdentifier("timeline.addTitle")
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
                HStack(spacing: 0) {
                    Color.clear
                        .frame(width: Self.gutterWidth, height: Self.rulerHeight)
                    ZStack(alignment: .leading) {
                        TimelineRuler(
                            duration: max(viewModel.timeline.duration, 8),
                            pixelsPerSecond: pixelsPerSecond
                        )
                        if let range = viewModel.exportRange.range {
                            Rectangle()
                                .fill(ColorPalette.accent.opacity(0.35))
                                .frame(width: range.duration * pixelsPerSecond)
                                .offset(x: range.start * pixelsPerSecond)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: Self.rulerHeight)
                }
                HStack(spacing: 0) {
                    laneLabel(title: "T1", icon: "textformat")
                        .frame(width: Self.gutterWidth, height: Self.titleLaneHeight)
                    titleLane
                        .frame(height: Self.titleLaneHeight)
                }
                HStack(spacing: 0) {
                    laneLabel(title: "V1", icon: "film")
                        .frame(width: Self.gutterWidth, height: Self.videoLaneHeight)
                    clipsLane
                        .frame(height: Self.videoLaneHeight, alignment: .top)
                }
                ForEach(Array(viewModel.timeline.audioTracks.enumerated()), id: \.offset) { trackIndex, trackClips in
                    HStack(spacing: 0) {
                        audioTrackLabel(trackIndex: trackIndex, clipCount: trackClips.count)
                            .frame(width: Self.gutterWidth, height: Self.audioLaneHeight)
                        audioLane(trackIndex: trackIndex, clips: trackClips)
                            .frame(height: Self.audioLaneHeight)
                    }
                }
            }
            playhead
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                viewModel.seek(to: (value.location.x - Self.gutterWidth) / pixelsPerSecond)
            }
        )
    }

    private var clipsLane: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.timeline.clips) { clip in
                TimelineClipView(
                    clip: clip,
                    name: name(for: clip),
                    waveform: viewModel.waveform(for: clip),
                    pixelsPerSecond: pixelsPerSecond,
                    isSelected: viewModel.selectedClipID == clip.id,
                    onSelect: { viewModel.selectClip(id: clip.id) },
                    onTrim: { edge, delta in
                        viewModel.trimClip(id: clip.id, edge: edge, by: delta)
                    },
                    onTrimEnded: { Task { await viewModel.commitTrim() } },
                    onDelete: { Task { await viewModel.deleteClip(id: clip.id) } },
                    onMove: { offset in Task { await viewModel.moveClip(id: clip.id, offset: offset) } },
                    canMoveLeft: viewModel.canMoveClip(id: clip.id, offset: -1),
                    canMoveRight: viewModel.canMoveClip(id: clip.id, offset: 1)
                )
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .leading) {
            if viewModel.timeline.clips.isEmpty {
                Text("Add media from the Media panel to start your edit.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .padding(.leading, 12)
                    .padding(.top, 12)
            }
        }
    }

    private var titleLane: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(ColorPalette.panelBackground)
            ForEach(viewModel.timeline.titles) { title in
                Button {
                    viewModel.selectTitle(id: title.id)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "textformat")
                            .font(.system(size: 9))
                        Text(title.headline)
                            .font(Typography.caption())
                            .lineLimit(1)
                    }
                    .foregroundStyle(ColorPalette.textPrimary)
                    .padding(.horizontal, 6)
                    .frame(
                        width: max(24, title.duration * pixelsPerSecond),
                        height: 24,
                        alignment: .leading
                    )
                    .background(
                        viewModel.selectedTitleID == title.id
                            ? ColorPalette.clipSelected
                            : ColorPalette.surfaceRaised
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(
                                viewModel.selectedTitleID == title.id
                                    ? ColorPalette.accent
                                    : ColorPalette.border
                            )
                    )
                }
                .buttonStyle(.plain)
                .offset(x: title.timelineStart * pixelsPerSecond)
                .accessibilityLabel("Title \(title.headline)")
                .accessibilityIdentifier("timeline.title")
            }
        }
        .overlay(alignment: .leading) {
            if viewModel.timeline.titles.isEmpty {
                Text("Add titles from the toolbar.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .padding(.leading, 12)
            }
        }
    }

    private func audioLane(trackIndex: Int, clips: [TimelineAudioClip]) -> some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(ColorPalette.panelBackground)
            ForEach(clips) { clip in
                TimelineAudioClipView(
                    clip: clip,
                    name: name(for: clip),
                    waveform: viewModel.waveform(for: clip),
                    pixelsPerSecond: pixelsPerSecond,
                    isSelected: viewModel.selectedAudioClipID == clip.id,
                    onSelect: { viewModel.selectAudioClip(id: clip.id) },
                    onTrim: { edge, delta in
                        viewModel.trimAudioClip(id: clip.id, edge: edge, by: delta)
                    },
                    onTrimEnded: { Task { await viewModel.commitTrim() } },
                    onMove: { start in Task { await viewModel.moveAudioClip(id: clip.id, toTimelineStart: start) } },
                    onDelete: { Task { await viewModel.deleteAudioClip(id: clip.id) } },
                    onSplit: {
                        viewModel.selectAudioClip(id: clip.id)
                        Task { await viewModel.splitAudioAtPlayhead() }
                    },
                    canSplitAtPlayhead: viewModel.timeline.canSplitAudioClip(
                        id: clip.id,
                        at: viewModel.playheadSeconds
                    )
                )
                .offset(x: clip.timelineStart * pixelsPerSecond)
            }
        }
        .overlay(alignment: .leading) {
            if clips.isEmpty {
                Text("Select an audio asset and press Add, or right-click it and choose Add to Audio Track at Playhead.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .padding(.leading, 12)
            }
        }
    }

    private func laneLabel(title: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10))
            Text(title)
                .font(Typography.caption())
        }
        .foregroundStyle(ColorPalette.textSecondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(ColorPalette.surfaceBackground)
        .accessibilityHidden(true)
    }

    private func audioTrackLabel(trackIndex: Int, clipCount: Int) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "waveform")
                .font(.system(size: 10))
            Text("A\(trackIndex + 1)")
                .font(Typography.caption())
            Spacer(minLength: 0)
            Button("Remove audio track", systemImage: "xmark") {
                Task { await viewModel.removeAudioTrack(at: trackIndex) }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .disabled(viewModel.timeline.audioTracks.count <= 1 || clipCount > 0)
            .help(
                viewModel.timeline.audioTracks.count <= 1
                    ? "At least one audio track is required"
                    : (clipCount > 0 ? "Delete the clips on this track first" : "Remove this audio track")
            )
            .accessibilityIdentifier("timeline.removeAudioTrack.\(trackIndex)")
        }
        .foregroundStyle(ColorPalette.textSecondary)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ColorPalette.surfaceBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Audio track \(trackIndex + 1)")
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
        .frame(width: 12, height: contentHeight)
        .offset(x: Self.gutterWidth + viewModel.playheadSeconds * pixelsPerSecond - 5)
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playhead")
        .accessibilityValue(viewModel.playheadSeconds.clockLabel)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                viewModel.skip(by: 1)
            case .decrement:
                viewModel.skip(by: -1)
            @unknown default:
                break
            }
        }
        .accessibilityIdentifier("timeline.playhead")
    }

    private func name(for clip: TimelineClip) -> String {
        viewModel.assets.first { $0.id == clip.assetID }?.name ?? "Clip"
    }

    private func name(for clip: TimelineAudioClip) -> String {
        viewModel.assets.first { $0.id == clip.assetID }?.name ?? "Audio"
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
        .accessibilityHidden(true)
    }

    private var tickStep: Double {
        let candidates: [Double] = [1, 2, 5, 10, 15, 30, 60, 120]
        return candidates.first { $0 * pixelsPerSecond >= 50 } ?? 120
    }
}

private struct TimelineClipView: View {
    let clip: TimelineClip
    let name: String
    let waveform: [Float]?
    let pixelsPerSecond: Double
    let isSelected: Bool
    let onSelect: () -> Void
    let onTrim: (TimelineClipEdge, Double) -> Void
    let onTrimEnded: () -> Void
    let onDelete: () -> Void
    let onMove: (Int) -> Void
    let canMoveLeft: Bool
    let canMoveRight: Bool

    @State private var lastTranslation: Double = 0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? ColorPalette.clipSelected : ColorPalette.clipFill)
            if let waveform, !waveform.isEmpty {
                WaveformView(peaks: waveform)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 6)
            }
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
                .disabled(!canMoveLeft)
            Button("Move Right") { onMove(1) }
                .disabled(!canMoveRight)
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) clip, \(clip.duration.clockLabel)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("timeline.videoClip")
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
            .accessibilityLabel(edge == .leading ? "Trim clip start" : "Trim clip end")
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? 0.1 : -0.1
                onTrim(edge, delta)
                onTrimEnded()
            }
    }
}
