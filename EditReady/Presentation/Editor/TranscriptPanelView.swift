import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct TranscriptPanelView: View {
    let viewModel: EditorViewModel
    let onAttachToAgent: (TranscriptWord) -> Void

    @State private var speechCleanupPlan: SpeechCleanupPlan?
    @State private var isSpeechCleanupPresented = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(ColorPalette.border)
            content
            Divider().overlay(ColorPalette.border)
            footer
        }
        .background(ColorPalette.sidebarBackground)
        .sheet(isPresented: $isSpeechCleanupPresented) {
            if let speechCleanupPlan {
                SpeechCleanupReviewView(viewModel: viewModel, plan: speechCleanupPlan)
            }
        }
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
                        ForEach(viewModel.speakerRuns) { run in
                            speakerSection(run)
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private func words(in run: SpeakerRun) -> [TranscriptWord] {
        let wordsByID = Dictionary(uniqueKeysWithValues: viewModel.transcriptWords.map { ($0.id, $0) })
        return run.wordIDs.compactMap { wordsByID[$0] }
    }

    private func speakerSection(_ run: SpeakerRun) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            speakerHeader(run)
            FlowLayout(spacing: 4) {
                ForEach(words(in: run)) { word in
                    if let pause = viewModel.pause(beforeWordID: word.id) {
                        pauseChip(pause)
                    }
                    wordChip(word)
                }
            }
        }
    }

    private func speakerHeader(_ run: SpeakerRun) -> some View {
        Menu {
            ForEach(["Speaker 1", "Speaker 2", "Speaker 3"], id: \.self) { speaker in
                Button(speaker) {
                    Task { await viewModel.assignSpeaker(speaker, toWordIDs: Set(run.wordIDs)) }
                }
            }
            Divider()
            Button("Clear Label") {
                Task { await viewModel.assignSpeaker(nil, toWordIDs: Set(run.wordIDs)) }
            }
        } label: {
            Label(run.speaker ?? "Unlabeled speaker", systemImage: "person.wave.2")
                .font(Typography.sectionHeader())
                .foregroundStyle(run.speaker == nil ? ColorPalette.textSecondary : ColorPalette.accent)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Reassign this speaker")
        .accessibilityIdentifier("transcript.speaker")
    }

    private func pauseChip(_ pause: TranscriptPause) -> some View {
        let stack = HStack(spacing: 3) {
            Image(systemName: "pause.fill")
                .accessibilityHidden(true)
            Text(String(format: "%.1fs", pause.range.duration))
            Button {
                Task { await viewModel.removePause(pause) }
            } label: {
                Image(systemName: "scissors")
            }
        }
        let f1 = stack.font(Typography.caption())
        let f2 = f1.foregroundStyle(ColorPalette.textSecondary)
        let f3 = f2.padding(.horizontal, 5)
        let f4 = f3.padding(.vertical, 2)
        let f5 = f4.background(ColorPalette.surfaceBackground)
        let chip = f5.clipShape(Capsule())
        return chip.accessibilityIdentifier("transcript.pause")
    }

    private func wordChip(_ word: TranscriptWord) -> some View {
        let label = Text(word.text)
            .font(Typography.body())
            .foregroundStyle(ColorPalette.textPrimary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(ColorPalette.surfaceRaised)
            .clipShape(RoundedRectangle(cornerRadius: 4))
        let b1 = Button {
            viewModel.seekToWord(word.id)
        } label: {
            label
        }
        let b2 = b1.buttonStyle(.plain)
        let b3 = b2.disabled(!viewModel.canSeek(toWordID: word.id))
        let b4 = b3.help(word.sourceRange.start.clockLabel)
        let b5 = b4.accessibilityLabel(word.text)
        let chip = b5.accessibilityHint("Seeks the playhead to this word")
        return chip.contextMenu {
            wordChipMenu(for: word)
        }
    }

    @ViewBuilder
    private func wordChipMenu(for word: TranscriptWord) -> some View {
        Button("Attach to Agent") { onAttachToAgent(word) }
        Divider()
        Button("Delete from Timeline", role: .destructive) {
            Task { await viewModel.deleteWord(word.id) }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button("Clean Speech", systemImage: "wand.and.stars") {
                speechCleanupPlan = viewModel.prepareSpeechCleanup()
                isSpeechCleanupPresented = speechCleanupPlan != nil
            }
            .disabled(viewModel.transcriptWords.isEmpty)
            .accessibilityIdentifier("transcript.cleanSpeech")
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
