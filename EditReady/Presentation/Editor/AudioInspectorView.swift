import SwiftUI

struct AudioInspectorView: View {
    let editorViewModel: EditorViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("AUDIO")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                if let clipID = editorViewModel.selectedAudioClipID,
                   let clip = editorViewModel.timeline.audioClip(id: clipID) {
                    controls(for: clip)
                } else {
                    Text("Select an audio clip on the timeline to duck it under speech.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                }
            }
            .padding(12)
        }
        .background(ColorPalette.sidebarBackground)
    }

    private func controls(for clip: TimelineAudioClip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let settings = clip.ducking {
                Toggle("Duck under speech", isOn: enabledBinding(for: clip))
                    .font(Typography.body())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .tint(ColorPalette.accent)
                    .accessibilityIdentifier("audio.duckingEnabled")
                slider(
                    "Ducked volume",
                    value: settings.duckedVolume,
                    range: 0...1,
                    format: "%.2f",
                    isEnabled: settings.isEnabled,
                    clipID: clip.id,
                    keyPath: \.duckedVolume
                )
                slider(
                    "Fade (seconds)",
                    value: settings.fadeSeconds,
                    range: 0...2,
                    format: "%.2fs",
                    isEnabled: settings.isEnabled,
                    clipID: clip.id,
                    keyPath: \.fadeSeconds
                )
                Button("Turn Off Ducking") {
                    Task { await editorViewModel.toggleDucking(forAudioClipID: clip.id) }
                }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("audio.duckingOff")
            } else {
                Text("Ducking is off for this clip. Music will stay at full volume under speech.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Button("Duck Under Speech") {
                    Task { await editorViewModel.toggleDucking(forAudioClipID: clip.id) }
                }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("audio.duckingOn")
            }
            Spacer(minLength: 0)
        }
    }

    private func enabledBinding(for clip: TimelineAudioClip) -> Binding<Bool> {
        Binding(
            get: { clip.ducking?.isEnabled ?? false },
            set: { newValue in
                guard var settings = clip.ducking else { return }
                settings.isEnabled = newValue
                editorViewModel.updateDucking(settings, forAudioClipID: clip.id)
                Task { await editorViewModel.commitDucking() }
            }
        )
    }

    private func slider(
        _ title: String,
        value: Double,
        range: ClosedRange<Double>,
        format: String,
        isEnabled: Bool,
        clipID: UUID,
        keyPath: WritableKeyPath<AudioDuckingSettings, Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Text(String(format: format, value))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
            Slider(
                value: Binding(
                    get: { value },
                    set: { newValue in
                        guard let clip = editorViewModel.timeline.audioClip(id: clipID),
                              var settings = clip.ducking else { return }
                        settings[keyPath: keyPath] = newValue
                        editorViewModel.updateDucking(settings, forAudioClipID: clipID)
                    }
                ),
                in: range,
                onEditingChanged: { editing in
                    if !editing {
                        Task { await editorViewModel.commitDucking() }
                    }
                }
            )
            .disabled(!isEnabled)
            .tint(ColorPalette.accent)
            .accessibilityLabel(title)
        }
    }
}
