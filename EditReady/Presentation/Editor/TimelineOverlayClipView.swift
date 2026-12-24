import SwiftUI

struct TimelineOverlayClipView: View {
    let clip: TimelineOverlayClip
    let name: String
    let pixelsPerSecond: Double
    let isSelected: Bool
    let onSelect: (Bool) -> Void
    let onTrim: (TimelineClipEdge, Double) -> Void
    let onTrimEnded: () -> Void
    let onMove: (Double) -> Void
    let onDelete: () -> Void
    let onSplit: () -> Void
    let canSplitAtPlayhead: Bool

    @State private var lastTrimTranslation: Double = 0
    @State private var dragTranslation: CGFloat = 0

    var body: some View {
        clipBody
            .frame(width: max(10, clip.duration * pixelsPerSecond), height: 56)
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
            .accessibilityLabel("\(name) overlay clip, \(clip.duration.clockLabel)")
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            .accessibilityIdentifier("timeline.overlayClip")
    }

    private var clipBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? ColorPalette.clipSelected : ColorPalette.surfaceRaised)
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
        .onTapGesture { onSelect(false) }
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
            .accessibilityLabel(edge == .leading ? "Trim overlay clip start" : "Trim overlay clip end")
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? 0.1 : -0.1
                onTrim(edge, delta)
                onTrimEnded()
            }
    }
}
