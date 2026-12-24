import SwiftUI

struct SpeedInspectorView: View {
    let editorViewModel: EditorViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("SPEED")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                if let clip = editorViewModel.selectedClip {
                    controls(forClip: clip)
                } else {
                    Text("Select a video clip on the timeline to adjust its speed.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                }
            }
            .padding(12)
        }
        .background(ColorPalette.sidebarBackground)
    }

    private func controls(forClip clip: TimelineClip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            speedControl(forClip: clip)
            freezeFrameControl(forClip: clip)
            HStack {
                Spacer()
                Button("Reset") {
                    Task { await editorViewModel.resetClipSpeed() }
                }
                .buttonStyle(EditorButtonStyle())
                .disabled(clip.speed == 1 && clip.freezeFrameTime == nil)
                .accessibilityIdentifier("speed.reset")
            }
        }
    }

    private func speedControl(forClip clip: TimelineClip) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Speed")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Text(String(format: "%.2fx", clip.speed))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
            Slider(
                value: speedBinding,
                in: 0.25...4.0,
                step: 0.25,
                onEditingChanged: { isEditing in
                    if !isEditing {
                        Task { await editorViewModel.commitClipSpeed() }
                    }
                }
            )
            .tint(ColorPalette.accent)
            .accessibilityLabel("Clip speed")
        }
    }

    private func freezeFrameControl(forClip clip: TimelineClip) -> some View {
        let freezeTime = clip.freezeFrameTime ?? clip.sourceRange.start
        let freezeRange = clip.sourceRange.start...clip.sourceRange.start + clip.sourceRange.duration
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Freeze frame")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Toggle("", isOn: freezeFrameBinding)
                    .toggleStyle(.switch)
                    .accessibilityLabel("Freeze frame")
            }
            Slider(
                value: freezeTimeBinding,
                in: freezeRange,
                onEditingChanged: { isEditing in
                    if !isEditing {
                        Task { await editorViewModel.persistAndRefresh() }
                    }
                }
            )
            .disabled(clip.freezeFrameTime == nil)
            .tint(ColorPalette.accent)
            .accessibilityLabel("Freeze frame time")
            HStack {
                Text(clip.freezeFrameTime.map { $0.clockLabel } ?? "—")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
            }
        }
    }

    private var speedBinding: Binding<Double> {
        Binding(
            get: { editorViewModel.selectedClip?.speed ?? 1 },
            set: { editorViewModel.setClipSpeed($0) }
        )
    }

    private var freezeFrameBinding: Binding<Bool> {
        Binding(
            get: { editorViewModel.selectedClip?.freezeFrameTime != nil },
            set: { isOn in
                if isOn {
                    editorViewModel.setClipFreezeFrame(
                        editorViewModel.selectedClip?.sourceRange.start ?? 0
                    )
                } else {
                    editorViewModel.setClipFreezeFrame(nil)
                }
            }
        )
    }

    private var freezeTimeBinding: Binding<Double> {
        Binding(
            get: { editorViewModel.selectedClip?.freezeFrameTime
                ?? editorViewModel.selectedClip?.sourceRange.start ?? 0 },
            set: { editorViewModel.setClipFreezeFrame($0) }
        )
    }
}
