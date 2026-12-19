import SwiftUI

struct MediaPoolView: View {
    let assets: [MediaAsset]
    let selectedAssetID: UUID?
    let thumbnails: [UUID: NSImage]
    let isAssetInUse: (MediaAsset) -> Bool
    let onSelect: (MediaAsset) -> Void
    let onAdd: (MediaAsset) -> Void
    let onAddToAudio: (MediaAsset) -> Void
    let onTranscribe: (MediaAsset) -> Void
    let onReveal: (MediaAsset) -> Void
    let onRemove: (MediaAsset) -> Void
    let onImport: () -> Void
    let onGenerate: () -> Void

    @State private var searchText = ""

    private var filteredAssets: [MediaAsset] {
        guard !searchText.isEmpty else { return assets }
        return assets.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(ColorPalette.border)
            searchField
            if filteredAssets.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredAssets) { asset in
                            MediaAssetRow(
                                asset: asset,
                                thumbnail: thumbnails[asset.id],
                                isSelected: selectedAssetID == asset.id,
                                isUsed: isAssetInUse(asset),
                                onSelect: { onSelect(asset) },
                                onAdd: { onAdd(asset) },
                                onAddToAudio: { onAddToAudio(asset) },
                                onTranscribe: { onTranscribe(asset) },
                                onReveal: { onReveal(asset) },
                                onRemove: { onRemove(asset) }
                            )
                        }
                    }
                    .padding(10)
                }
            }
        }
        .background(ColorPalette.sidebarBackground)
    }

    private var header: some View {
        HStack {
            Text("MEDIA")
                .font(Typography.sectionHeader())
                .tracking(0.8)
                .foregroundStyle(ColorPalette.textSecondary)
            Spacer()
            Button("Generate", systemImage: "sparkles") { onGenerate() }
                .buttonStyle(EditorButtonStyle())
                .help("Generate media with AI")
                .accessibilityIdentifier("media.generate")
            Button("Import", systemImage: "plus") { onImport() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("media.import")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ColorPalette.textSecondary)
            TextField("Search media", text: $searchText)
                .textFieldStyle(.plain)
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textPrimary)
                .accessibilityLabel("Search media")
            if !searchText.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { searchText = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(ColorPalette.textSecondary)
            }
        }
        .padding(8)
        .background(ColorPalette.surfaceBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ColorPalette.border))
        .padding(10)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: assets.isEmpty ? "film.stack" : "magnifyingglass")
                .font(.system(size: 26))
                .foregroundStyle(ColorPalette.textSecondary)
            Text(assets.isEmpty ? "No media yet" : "No matches")
                .font(Typography.body())
                .foregroundStyle(ColorPalette.textSecondary)
            Text(assets.isEmpty ? "Import video or audio to get started." : "Try a different search.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct MediaAssetRow: View {
    let asset: MediaAsset
    let thumbnail: NSImage?
    let isSelected: Bool
    let isUsed: Bool
    let onSelect: () -> Void
    let onAdd: () -> Void
    let onAddToAudio: () -> Void
    let onTranscribe: () -> Void
    let onReveal: () -> Void
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            mediaBadge
            VStack(alignment: .leading, spacing: 2) {
                Text(asset.name)
                    .font(Typography.body())
                    .lineLimit(1)
                    .foregroundStyle(ColorPalette.textPrimary)
                Text(asset.duration.clockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            Spacer()
            HStack(spacing: 4) {
                Button("Transcribe", systemImage: "text.bubble") { onTranscribe() }
                    .help("Transcribe")
                    .accessibilityIdentifier("media.transcribe")
                Button("Add", systemImage: "plus") { onAdd() }
                    .help("Add to timeline")
                    .accessibilityIdentifier("media.add")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(ColorPalette.accent)
            .opacity(isHovered || isSelected ? 1 : 0.5)
        }
        .padding(8)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isSelected ? ColorPalette.accent : ColorPalette.border)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2, perform: onAdd)
        .onTapGesture(perform: onSelect)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(asset.name), \(asset.kind == .video ? "video" : "audio"), \(asset.duration.clockLabel)"
        )
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("media.row")
        .contextMenu {
            Button("Add to Timeline") { onAdd() }
            if asset.kind == .audio {
                Button("Add to Audio Track at Playhead") { onAddToAudio() }
            }
            Button("Transcribe") { onTranscribe() }
            Button("Reveal in Finder") { onReveal() }
            Divider()
            Button("Remove from Library", role: .destructive) { onRemove() }
                .disabled(isUsed)
        }
    }

    private var mediaBadge: some View {
        Group {
            if let thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: asset.kind == .video ? "film" : "waveform")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ColorPalette.accent)
            }
        }
        .frame(width: 44, height: 28)
        .background(ColorPalette.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var backgroundColor: Color {
        if isSelected { return ColorPalette.surfaceRaised }
        return isHovered ? ColorPalette.surfaceRaised : ColorPalette.surfaceBackground
    }
}
