import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct TranscriptPanelView: View {
    let viewModel: EditorViewModel
    let onAttachToAgent: (TranscriptWord) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(ColorPalette.border)
            content
            Divider().overlay(ColorPalette.border)
            footer
        }
        .background(ColorPalette.sidebarBackground)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("TRANSCRIPT")
                .font(Typography.sectionHeader())
                .tracking(0.8)
                .foregroundStyle(ColorPalette.textSecondary)
            Spacer()
            if viewModel.isTranscribing {
                ProgressView().controlSize(.small)
            }
            Button("Transcribe", systemImage: "text.bubble") {
                Task { await viewModel.transcribeSelectedAsset() }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .disabled(viewModel.selectedAssetID == nil || viewModel.isTranscribing)
            .help("Transcribe selected media")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var content: some View {
        Group {
            if viewModel.transcriptWords.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "text.bubble")
                        .font(.system(size: 26))
                        .foregroundStyle(ColorPalette.textSecondary)
                    Text("No transcript yet")
                        .font(Typography.body())
                        .foregroundStyle(ColorPalette.textSecondary)
                    Text("Select media and transcribe to edit by text.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(viewModel.transcriptAssetName)
                            .font(Typography.caption())
                            .foregroundStyle(ColorPalette.textSecondary)
                        FlowLayout(spacing: 4) {
                            ForEach(viewModel.transcriptWords) { word in
                                wordChip(word)
                            }
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private func wordChip(_ word: TranscriptWord) -> some View {
        Button {
            viewModel.seekToWord(word.id)
        } label: {
            Text(word.text)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(ColorPalette.surfaceRaised)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(word.text)
        .accessibilityHint("Seeks the playhead to this word")
        .contextMenu {
            Button("Attach to Agent") { onAttachToAgent(word) }
            Divider()
            Button("Delete from Timeline", role: .destructive) {
                Task { await viewModel.deleteWord(word.id) }
            }
        }
        .help(word.sourceRange.start.clockLabel)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button("Clean Fillers", systemImage: "wand.and.stars") {
                Task { await viewModel.removeFillerWordsFromTranscript() }
            }
            .disabled(viewModel.transcriptWords.isEmpty)
            Button(
                "Captions",
                systemImage: viewModel.isShowingCaptions ? "captions.bubble.fill" : "captions.bubble"
            ) {
                viewModel.toggleCaptions()
            }
            Spacer()
            Button("SRT", systemImage: "square.and.arrow.up") { exportCaptions() }
                .disabled(viewModel.captionCues.isEmpty)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(EditorButtonStyle())
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func exportCaptions() {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: "srt") ?? .plainText,
            defaultName: "Captions.srt"
        ) else { return }
        Task { await viewModel.exportCaptions(to: url) }
    }
}
