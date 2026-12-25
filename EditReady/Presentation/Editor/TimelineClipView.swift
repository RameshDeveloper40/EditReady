import SwiftUI

struct TimelineClipView: View {
    let clip: TimelineClip
    let name: String
    let waveform: [Float]?
    let pixelsPerSecond: Double
    let isSelected: Bool
    var isAgentEdited: Bool = false
    var isPendingAgentEdit: Bool = false
    let onSelect: (Bool) -> Void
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
                .strokeBorder(
                    (isSelected || isAgentEdited || isPendingAgentEdit) ? ColorPalette.accent : ColorPalette.border,
                    style: StrokeStyle(
                        lineWidth: isAgentEdited ? 3 : (isPendingAgentEdit ? 2 : (isSelected ? 2 : 1)),
                        dash: isPendingAgentEdit ? [5, 3] : []
                    )
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            let flags = NSEvent.modifierFlags
            onSelect(flags.contains(.command) || flags.contains(.shift))
        }
        .contextMenu {
            Button("Move Left") { onMove(-1) }
                .disabled(!canMoveLeft)
            Button("Move Right") { onMove(1) }
                .disabled(!canMoveRight)
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            isAgentEdited
                ? "\(name) clip, \(clip.duration.clockLabel), edited by agent"
                : isPendingAgentEdit
                    ? "\(name) clip, \(clip.duration.clockLabel), pending agent edit"
                    : "\(name) clip, \(clip.duration.clockLabel)"
        )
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
