import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EditorView: View {
    @State private var viewModel: EditorViewModel
    @State private var agentViewModel: AgentChatViewModel
    private let agentBridge: AgentBridge
    private let mcpService: MCPService
    private let logExporting: any LogExporting
    @State private var isImporting = false
    @State private var isGenerationPresented = false
    @State private var isShortcutsPresented = false
    @State private var isCaptionStylesPresented = false
    @State private var isExportQueuePresented = false
    @State private var isVersionsPresented = false
    @State private var isMCPPresented = false
    @State private var isDebugPresented = false
    @State private var isLibraryPresented = false
    @State private var inspectorMode: InspectorMode = .chat

    init(
        viewModel: EditorViewModel,
        agentViewModel: AgentChatViewModel,
        agentBridge: AgentBridge,
        mcpService: MCPService,
        logExporting: any LogExporting
    ) {
        _viewModel = State(initialValue: viewModel)
        _agentViewModel = State(initialValue: agentViewModel)
        self.agentBridge = agentBridge
        self.mcpService = mcpService
        self.logExporting = logExporting
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(ColorPalette.border)
            HSplitView {
                MediaPoolView(
                    assets: viewModel.assets,
                    selectedAssetID: viewModel.selectedAssetID,
                    thumbnails: viewModel.thumbnails,
                    isAssetInUse: viewModel.isAssetInUse,
                    onSelect: viewModel.selectAsset,
                    onAdd: { asset in Task { await viewModel.addAssetToTimeline(asset) } },
                    onAddToAudio: { asset in Task { await viewModel.addAudioAssetToTimeline(asset) } },
                    onTranscribe: { asset in Task { await viewModel.transcribe(asset) } },
                    onReveal: { asset in
                        Task {
                            if let url = await viewModel.mediaURL(for: asset) {
                                NSWorkspace.shared.activateFileViewerSelecting([url])
                            }
                        }
                    },
                    onRemove: { asset in Task { await viewModel.removeAsset(asset) } },
                    onImport: { isImporting = true },
                    onGenerate: { isGenerationPresented = true }
                )
                .frame(minWidth: 220, idealWidth: 260, maxWidth: 360)
                editorArea
                    .frame(minWidth: 560)
                InspectorPanelView(
                    editorViewModel: viewModel,
                    chatViewModel: agentViewModel,
                    mode: $inspectorMode
                )
                    .frame(minWidth: 280, idealWidth: 320, maxWidth: 400)
            }
        }
        .background(ColorPalette.editorBackground)
        .overlay(alignment: .bottom) { noticeBanner }
        .animation(.default, value: viewModel.noticeMessage)
        .preferredColorScheme(.dark)
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.movie, .audio, .xml],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                let fcpxmlURLs = urls.filter { $0.pathExtension.lowercased() == "xml" || $0.pathExtension.lowercased() == "fcpxml" }
                let mediaURLs = urls.filter { !fcpxmlURLs.contains($0) }
                Task {
                    if !mediaURLs.isEmpty {
                        await viewModel.importMedia(from: mediaURLs)
                    }
                    for fcpxmlURL in fcpxmlURLs {
                        viewModel.beginFCPXMLImport(from: fcpxmlURL)
                    }
                }
            case .failure(let error):
                viewModel.present(error)
            }
        }
        .alert(
            "Replace the current timeline?",
            isPresented: Binding(
                get: { viewModel.isConfirmingFCPXMLImport },
                set: { if !$0 { viewModel.cancelFCPXMLImport() } }
            )
        ) {
            Button("Import", role: .destructive) {
                Task { await viewModel.confirmFCPXMLImport() }
            }
            Button("Cancel", role: .cancel) {
                viewModel.cancelFCPXMLImport()
            }
        } message: {
            Text("Importing FCPXML replaces the clips, audio and titles on the timeline. Undo can restore them.")
        }
        .sheet(isPresented: $isGenerationPresented) {
            GenerationPanelView(viewModel: viewModel)
        }
        .sheet(isPresented: $isVersionsPresented) {
            VersionsPanelView(viewModel: viewModel)
        }
        .sheet(isPresented: $isShortcutsPresented) {
            ShortcutEditorView(viewModel: viewModel)
        }
        .sheet(isPresented: $isCaptionStylesPresented) {
            CaptionStyleGalleryView(viewModel: viewModel)
        }
        .sheet(isPresented: $isExportQueuePresented) {
            ExportQueueView(viewModel: viewModel)
        }
        .sheet(isPresented: $isMCPPresented) {
            MCPSettingsView(service: mcpService)
        }
        .sheet(isPresented: $isDebugPresented) {
            DebugSettingsView(logExporting: logExporting)
        }
        .sheet(isPresented: $isLibraryPresented) {
            MediaLibraryView(editorViewModel: viewModel)
        }
        .task { await viewModel.load() }
        .task { await agentBridge.run() }
        .task { mcpService.startIfEnabled() }
        .onDisappear { viewModel.tearDown() }
        .alert("Something Went Wrong", isPresented: errorAlertBinding) {
            Button("OK", role: .cancel) { viewModel.clearError() }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var noticeBanner: some View {
        if let notice = viewModel.noticeMessage {
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                    .accessibilityHidden(true)
                Text(notice)
                    .font(Typography.caption())
                Button("Dismiss notice", systemImage: "xmark") {
                    viewModel.clearNotice()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss notice")
            }
            .foregroundStyle(ColorPalette.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(ColorPalette.surfaceRaised)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(ColorPalette.border))
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("notice.banner")
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "film.stack")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ColorPalette.accent)
                .accessibilityHidden(true)
            ProjectNameField(name: viewModel.projectName) { newName in
                Task { await viewModel.renameProject(to: newName) }
            }
            Spacer()
            HStack(spacing: 8) {
                Button("Import Media", systemImage: "square.and.arrow.down") { isImporting = true }
                    .keyboardShortcut(for: .importMedia, in: viewModel)
                    .help("Import media (⌘I)")
                    .accessibilityIdentifier("toolbar.import")
                Button("Undo", systemImage: "arrow.uturn.backward") {
                    Task { await viewModel.undo() }
                }
                .disabled(!viewModel.canUndo)
                .keyboardShortcut(for: .undo, in: viewModel)
                .help("Undo (\(viewModel.shortcutBinding(for: .undo).displayName))")
                .accessibilityIdentifier("toolbar.undo")
                Button("Redo", systemImage: "arrow.uturn.forward") {
                    Task { await viewModel.redo() }
                }
                .disabled(!viewModel.canRedo)
                .keyboardShortcut(for: .redo, in: viewModel)
                .help("Redo (\(viewModel.shortcutBinding(for: .redo).displayName))")
                .accessibilityIdentifier("toolbar.redo")
                Button("Versions", systemImage: "clock.arrow.circlepath") {
                    isVersionsPresented = true
                }
                .help("Named versions and checkpoints")
                .accessibilityIdentifier("toolbar.versions")
                Button("Shortcuts", systemImage: "keyboard") {
                    isShortcutsPresented = true
                }
                .help("Keyboard shortcuts")
                .accessibilityIdentifier("toolbar.shortcuts")
                Button("Caption Styles", systemImage: "character.bubble") {
                    isCaptionStylesPresented = true
                }
                .help("Caption styles")
                .accessibilityIdentifier("toolbar.captionStyles")
                Button("Library", systemImage: "music.note.list") {
                    isLibraryPresented = true
                }
                .help("Built-in music and sound effects")
                .accessibilityIdentifier("toolbar.library")
                Button("Transcript", systemImage: "text.bubble") {
                    inspectorMode = inspectorMode == .transcript ? .chat : .transcript
                }
                .help("Show the transcript inspector")
                .accessibilityIdentifier("toolbar.transcript")
                Button("MCP Server", systemImage: "network") {
                    isMCPPresented = true
                }
                .help("Let external agents edit this project over MCP")
                .accessibilityIdentifier("toolbar.mcp")
                Button("Debug Logs", systemImage: "ladybug") {
                    isDebugPresented = true
                }
                .help("Capture and export the app logs")
                .accessibilityIdentifier("toolbar.debug")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            canvasMenu
            exportMenu
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ColorPalette.sidebarBackground)
    }

    private var canvasMenu: some View {
        Menu {
            ForEach(CanvasPreset.allCases) { preset in
                Button {
                    Task { await viewModel.setCanvas(preset) }
                } label: {
                    if viewModel.canvas == preset.canvasSize {
                        Label(preset.title, systemImage: "checkmark")
                    } else {
                        Text(preset.title)
                    }
                }
            }
        } label: {
            Label("Canvas", systemImage: "rectangle.dashed")
                .font(Typography.caption())
                .labelStyle(.iconOnly)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ColorPalette.surfaceRaised)
                .foregroundStyle(ColorPalette.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(ColorPalette.border)
                )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Canvas aspect ratio")
        .accessibilityLabel("Canvas aspect ratio")
        .accessibilityIdentifier("toolbar.canvas")
    }

    private var exportMenu: some View {
        Menu {
            Button("Export Video…") { exportVideo(includeCaptions: false) }
                .disabled(viewModel.timeline.isEmpty)
            Button("Export Video with Captions…") { exportVideo(includeCaptions: true) }
                .disabled(viewModel.captionCues.isEmpty)
            Button("Export Motion Graphics (ProRes 4444)…") { exportMotionGraphics() }
                .disabled(viewModel.timeline.titles.isEmpty)
                .accessibilityIdentifier("export.motionGraphics")
            Button("Export Captions (SRT)…") { exportCaptions() }
                .disabled(viewModel.captionCues.isEmpty)
            Button("Export EDL…") { exportEDL() }
                .disabled(viewModel.timeline.isEmpty)
            Button("Export FCPXML…") { exportFCPXML() }
                .disabled(viewModel.timeline.isEmpty)
            Divider()
            Button("Export Queue…") { isExportQueuePresented = true }
                .accessibilityIdentifier("export.queue")
            Divider()
            Picker("Export Size", selection: $viewModel.exportTargetMegabytes) {
                Text("Best Quality").tag(0.0)
                Text("25 MB").tag(25.0)
                Text("50 MB").tag(50.0)
                Text("100 MB").tag(100.0)
            }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
                .font(Typography.caption())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ColorPalette.accent)
                .foregroundStyle(ColorPalette.onAccent)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .keyboardShortcut(for: .export, in: viewModel)
        .accessibilityIdentifier("toolbar.export")
        .accessibilityLabel("Export")
    }

    private var editorArea: some View {
        VStack(spacing: 0) {
            preview
            transportBar
            Divider().overlay(ColorPalette.border)
            TimelineView(viewModel: viewModel)
                .frame(minHeight: 240, idealHeight: 300, maxHeight: 380)
        }
        .background(ColorPalette.panelBackground)
    }

    private var preview: some View {
        ZStack {
            Color.black
            PlayerView(player: viewModel.player)
                .aspectRatio(viewModel.canvas.aspectRatio, contentMode: .fit)
                .accessibilityLabel("Video preview")
            if viewModel.timeline.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "play.rectangle")
                        .font(.system(size: 34))
                        .foregroundStyle(ColorPalette.textSecondary)
                        .accessibilityHidden(true)
                    Text("No preview yet")
                        .font(Typography.body())
                        .foregroundStyle(ColorPalette.textSecondary)
                    Text("Import media, then add a clip to the timeline.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
                }
                .accessibilityElement(children: .combine)
            }
            if let activeTitle = viewModel.activeTitle {
                MotionGraphicsPreviewView(template: activeTitle)
                    .allowsHitTesting(false)
            }
            if let cue = viewModel.currentCaptionCue {
                CaptionPreviewView(cue: cue, style: viewModel.captionStyle(for: cue.sourceAssetID))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var transportBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Button("Back 5 seconds", systemImage: "gobackward.5") { viewModel.skip(by: -5) }
                    .help("Back 5 seconds")
                Button {
                    viewModel.togglePlayback()
                } label: {
                    Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 30, height: 30)
                        .background(ColorPalette.accent)
                        .foregroundStyle(ColorPalette.onAccent)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(for: .playPause, in: viewModel)
                .help("Play or pause (\(viewModel.shortcutBinding(for: .playPause).displayName))")
                .accessibilityLabel(viewModel.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("transport.play")
                Button("Forward 5 seconds", systemImage: "goforward.5") { viewModel.skip(by: 5) }
                    .help("Forward 5 seconds")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())

            Text(viewModel.playheadSeconds.clockLabel)
                .font(Typography.mono())
                .foregroundStyle(ColorPalette.textPrimary)
            Text("/")
                .foregroundStyle(ColorPalette.textSecondary)
            Text(viewModel.timeline.duration.clockLabel)
                .font(Typography.mono())
                .foregroundStyle(ColorPalette.textSecondary)
            if let range = viewModel.effectiveExportRange {
                Text("In/Out \(range.start.shortClockLabel)-\(range.end.shortClockLabel)")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.accent)
                    .accessibilityIdentifier("transport.exportRange")
            }
            if viewModel.exportTarget.megabytes != nil {
                Text(viewModel.exportTarget.label)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .accessibilityIdentifier("transport.exportTarget")
            }

            Slider(value: playheadBinding, in: 0...max(viewModel.timeline.duration, 0.01))
                .tint(ColorPalette.accent)
                .accessibilityLabel("Playhead")
                .accessibilityValue(viewModel.playheadSeconds.clockLabel)
                .accessibilityIdentifier("transport.slider")

            Button(
                "Captions",
                systemImage: viewModel.isShowingCaptions ? "captions.bubble.fill" : "captions.bubble"
            ) {
                viewModel.toggleCaptions()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(EditorButtonStyle())
            .help("Toggle captions")
            .accessibilityIdentifier("transport.captions")
            .accessibilityValue(viewModel.isShowingCaptions ? "On" : "Off")

            if case .exporting = viewModel.exportState {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Button("Cancel Export", systemImage: "xmark") { viewModel.cancelExport() }
                        .labelStyle(.iconOnly)
                        .buttonStyle(EditorButtonStyle())
                        .help("Cancel export")
                }
            }
            if case .finished(let url) = viewModel.exportState {
                Button("Reveal \(url.lastPathComponent)", systemImage: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("export.reveal")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(ColorPalette.surfaceBackground)
    }

    private var playheadBinding: Binding<Double> {
        Binding(get: { viewModel.playheadSeconds }, set: { viewModel.seek(to: $0) })
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented { viewModel.clearError() }
            }
        )
    }

    private func exportVideo(includeCaptions: Bool) {
        guard let url = NSSavePanel.present(contentType: .mpeg4Movie, defaultName: "Edit.mp4") else { return }
        Task { await viewModel.enqueueExport(to: url, includeCaptions: includeCaptions) }
    }

    private func exportMotionGraphics() {
        guard let url = NSSavePanel.present(contentType: .quickTimeMovie, defaultName: "MotionGraphics.mov") else { return }
        Task { await viewModel.enqueueMotionGraphicsExport(to: url) }
    }

    private func exportCaptions() {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: "srt") ?? .plainText,
            defaultName: "Captions.srt"
        ) else { return }
        Task { await viewModel.exportCaptions(to: url) }
    }

    private func exportEDL() {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: "edl") ?? .plainText,
            defaultName: "Edit.edl"
        ) else { return }
        Task { await viewModel.exportEDL(to: url) }
    }

    private func exportFCPXML() {
        guard let url = NSSavePanel.present(
            contentType: UTType(filenameExtension: "fcpxml") ?? .xml,
            defaultName: "Edit.fcpxml"
        ) else { return }
        Task { await viewModel.exportFCPXML(to: url) }
    }
}
