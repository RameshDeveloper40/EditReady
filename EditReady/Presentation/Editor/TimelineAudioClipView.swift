import SwiftUI

struct TimelineAudioClipView: View {
    let clip: TimelineAudioClip
    let name: String
    let waveform: [Float]?
    let pixelsPerSecond: Double
    let isSelected: Bool
    let onSelect: () -> Void
    let onTrim: (TimelineClipEdge, Double) -> Void
    let onTrimEnded: () -> Void
    let onMove: (Double) -> Void
    let onDelete: () -> Void
    let onSplit: () -> Void
    let canSplitAtPlayhead: Bool
    var onToggleDucking: () -> Void = {}

    @State private var lastTrimTranslation: Double = 0
    @State private var dragTranslation: CGFloat = 0

    var body: some View {
        clipBody
            .frame(width: max(10, clip.duration * pixelsPerSecond), height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(
                        isSelected ? ColorPalette.accent : ColorPalette.border,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
            .offset(x: dragTranslation)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name) audio clip, \(clip.duration.clockLabel)")
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            .accessibilityIdentifier("timeline.audioClip")
    }

    private var clipBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? ColorPalette.clipSelected : ColorPalette.surfaceRaised)
            if let waveform, !waveform.isEmpty {
                WaveformView(peaks: waveform)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 5)
            }
            VStack(spacing: 1) {
                Text(name)
                    .font(Typography.caption())
                    .lineLimit(1)
                    .foregroundStyle(ColorPalette.textPrimary)
                Text(clip.duration.clockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            .padding(.horizontal, 10)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .gesture(
            DragGesture(minimumDistance: 3)
                .onChanged { value in
                    dragTranslation = value.translation.width
                }
                .onEnded { value in
                    dragTranslation = 0
                    onMove(max(0, clip.timelineStart + value.translation.width / pixelsPerSecond))
                }
        )
        .contextMenu {
            Button("Split at Playhead") { onSplit() }
                .disabled(!canSplitAtPlayhead)
            Button(clip.ducking == nil ? "Duck Under Speech" : "Turn Off Ducking") { onToggleDucking() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
        .overlay(alignment: .leading) { trimHandle(edge: .leading) }
        .overlay(alignment: .trailing) { trimHandle(edge: .trailing) }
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
                        onTrim(edge, seconds - lastTrimTranslation)
                        lastTrimTranslation = seconds
                    }
                    .onEnded { _ in
                        lastTrimTranslation = 0
                        onTrimEnded()
                    }
            )
            .accessibilityLabel(edge == .leading ? "Trim audio clip start" : "Trim audio clip end")
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? 0.1 : -0.1
                onTrim(edge, delta)
                onTrimEnded()
            }
    }
}
