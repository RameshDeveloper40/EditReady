import SwiftUI

struct TimelineView: View {
    static let basePixelsPerSecond = 60.0
    private static let rulerHeight = 26.0
    private static let titleLaneHeight = 34.0
    private static let videoLaneHeight = 80.0
    private static let overlayLaneHeight = 56.0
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
            + Self.overlayLaneHeight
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
            Button("Add Marker", systemImage: "flag") {
                Task { await viewModel.addMarker(name: "Marker", at: viewModel.playheadSeconds) }
            }
            .help("Add a marker at the playhead")
            .accessibilityIdentifier("timeline.addMarker")
            Button("Split", systemImage: "scissors") { Task { await viewModel.splitAtPlayhead() } }
                .disabled(!viewModel.canSplitAtPlayhead)
                .keyboardShortcut(for: .split, in: viewModel)
                .help("Split at playhead (\(viewModel.shortcutBinding(for: .split).displayName))")
                .accessibilityIdentifier("timeline.split")
            Button("Move Left", systemImage: "arrow.left") { Task { await viewModel.moveSelectedClip(offset: -1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: -1))
                .help("Move selected clip left")
                .help("Move selected clip left")
            Button("Move Right", systemImage: "arrow.right") { Task { await viewModel.moveSelectedClip(offset: 1) } }
                .disabled(!viewModel.canMoveSelectedClip(offset: 1))
                .help("Move selected clip right")
                .help("Move selected clip right")
            Button("Select All", systemImage: "checklist") { viewModel.selectAllClips() }
                .disabled(viewModel.timeline.clips.isEmpty)
                .keyboardShortcut(for: .selectAll, in: viewModel)
                .help("Select all clips (\(viewModel.shortcutBinding(for: .selectAll).displayName))")
                .accessibilityIdentifier("timeline.selectAll")
            Button("Delete", systemImage: "trash") { Task { await viewModel.deleteSelectedClip() } }
                .disabled(
                    viewModel.selectedClipIDs.isEmpty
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
                            pixelsPerSecond: pixelsPerSecond,
                            markers: viewModel.timeline.markers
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
                    laneLabel(title: "V2", icon: "square.on.circle")
                        .frame(width: Self.gutterWidth, height: Self.overlayLaneHeight)
                    overlayLane
                        .frame(height: Self.overlayLaneHeight, alignment: .top)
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
                        audioLane(trackIndex: trackIndex, clips: trackClips, showsEmptyHint: trackIndex == 0)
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
                    isSelected: viewModel.selectedClipIDs.contains(clip.id),
                    isAgentEdited: viewModel.agentEditedClipID == clip.id,
                    isPendingAgentEdit: viewModel.pendingPreviewClipIDs.contains(clip.id),
                    onSelect: { extending in
                        if extending {
                            viewModel.toggleClipSelection(id: clip.id)
                        } else {
                            viewModel.selectClip(id: clip.id)
                        }
                    },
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

    private var overlayLane: some View {
        let onSelectOverlay: (TimelineOverlayClip, Bool) -> Void = { clip, extending in
            if extending {
                viewModel.toggleOverlayClipSelection(id: clip.id, extending: true)
            } else {
                viewModel.selectOverlayClip(id: clip.id)
            }
        }
        return ZStack(alignment: .leading) {
            Rectangle()
                .fill(ColorPalette.panelBackground)
            ForEach(viewModel.overlayClips) { clip in
                TimelineOverlayClipView(
                    clip: clip,
                    name: name(for: clip),
                    pixelsPerSecond: pixelsPerSecond,
                    isSelected: viewModel.selectedOverlayClipIDs.contains(clip.id),
                    onSelect: { extending in
                        onSelectOverlay(clip, extending)
                    },
                    onTrim: { edge, delta in
                        viewModel.trimOverlayClip(id: clip.id, edge: edge, by: delta)
                    },
                    onTrimEnded: { Task { await viewModel.commitOverlayTrim() } },
                    onMove: { start in Task { await viewModel.moveOverlayClip(id: clip.id, toTimelineStart: start) } },
                    onDelete: { Task { await viewModel.deleteOverlayClip(id: clip.id) } },
                    onSplit: {
                        viewModel.selectOverlayClip(id: clip.id)
                        Task { await viewModel.splitOverlayAtPlayhead() }
                    },
                    canSplitAtPlayhead: viewModel.canSplitOverlayAtPlayhead()
                )
                .offset(x: clip.timelineStart * pixelsPerSecond)
            }
        }
        .overlay(alignment: .leading) {
            if viewModel.overlayClips.isEmpty {
                Text("Add B-roll overlays on the V2 track.")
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

    private func audioLane(trackIndex: Int, clips: [TimelineAudioClip], showsEmptyHint: Bool) -> some View {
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
                    ),
                    onToggleDucking: { Task { await viewModel.toggleDucking(forAudioClipID: clip.id) } }
                )
                .offset(x: clip.timelineStart * pixelsPerSecond)
            }
        }
        .overlay(alignment: .leading) {
            if clips.isEmpty && showsEmptyHint {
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
        let settings = viewModel.audioTrackSettings(at: trackIndex)
        return HStack(spacing: 4) {
            Image(systemName: "waveform")
                .font(.system(size: 10))
            Text("A\(trackIndex + 1)")
                .font(Typography.caption())
            Spacer(minLength: 0)
            Button {
                Task { await viewModel.setAudioTrackEnabled(!settings.isEnabled, trackIndex: trackIndex) }
            } label: {
                Image(systemName: settings.isEnabled ? "speaker.wave.3.fill" : "speaker.wave.3")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .disabled(!settings.isEnabled)
            .help(settings.isEnabled ? "Disable audio track \(trackIndex + 1)" : "Enable audio track \(trackIndex + 1)")
            .accessibilityIdentifier("timeline.audioTrackEnabled.\(trackIndex)")
            Button {
                Task { await viewModel.setAudioTrackMuted(!settings.isMuted, trackIndex: trackIndex) }
            } label: {
                Image(systemName: settings.isMuted ? "speaker.slash.fill" : "speaker.fill")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .disabled(!settings.isEnabled)
            .help(settings.isMuted ? "Unmute audio track \(trackIndex + 1)" : "Mute audio track \(trackIndex + 1)")
            .accessibilityIdentifier("timeline.audioTrackMuted.\(trackIndex)")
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

    private func name(for clip: TimelineOverlayClip) -> String {
        viewModel.assets.first { $0.id == clip.assetID }?.name ?? "Overlay"
    }
}
