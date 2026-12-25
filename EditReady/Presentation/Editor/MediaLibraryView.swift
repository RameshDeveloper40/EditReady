import AVFoundation
import SwiftUI

struct MediaLibraryView: View {
    let editorViewModel: EditorViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var playingItemID: String?
    @State private var statusMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LIBRARY")
                    .font(Typography.sectionHeader())
                    .tracking(0.8)
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("library.close")
            }
            Text("Built-in music and effects, generated on this Mac. Preview before you insert.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
            ForEach(MediaLibraryCatalog.items) { item in
                row(for: item)
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .accessibilityIdentifier("library.status")
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 460, height: 340)
        .background(ColorPalette.sidebarBackground)
        .onDisappear { stopPlayback() }
    }

    private func row(for item: MediaLibraryCatalogItem) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(Typography.body())
                    .foregroundStyle(ColorPalette.textPrimary)
                Text("\(item.summary) (\(item.durationSeconds.formattedDurationLabel))")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Button(playingItemID == item.id ? "Stop" : "Preview") {
                togglePreview(for: item)
            }
            .buttonStyle(EditorButtonStyle())
            .accessibilityIdentifier("library.preview.\(item.id)")
            Button("Insert") {
                Task {
                    let outcome = await editorViewModel.insertLibraryItem(item)
                    if outcome == .performed {
                        dismiss()
                    } else if case .skipped(let reason) = outcome {
                        statusMessage = reason
                    }
                }
            }
            .buttonStyle(EditorButtonStyle(prominent: true))
            .accessibilityIdentifier("library.insert.\(item.id)")
        }
        .padding(10)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func togglePreview(for item: MediaLibraryCatalogItem) {
        if playingItemID == item.id {
            stopPlayback()
            return
        }
        do {
            let url = try editorViewModel.libraryAudioURL(for: item)
            let previewPlayer = AVPlayer(url: url)
            player = previewPlayer
            playingItemID = item.id
            previewPlayer.play()
            statusMessage = nil
        } catch {
            statusMessage = "Preview failed: \(error.localizedDescription)"
        }
    }

    private func stopPlayback() {
        player?.pause()
        player = nil
        playingItemID = nil
    }
}

private extension Double {
    var formattedDurationLabel: String {
        self < 1 ? String(format: "%.0fms", self * 1000) : String(format: "%.1fs", self)
    }
}
