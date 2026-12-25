import SwiftUI

struct CaptionStyleGalleryView: View {
    let viewModel: EditorViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var selectedSourceID: UUID?
    @State private var isPreviewPulsing = false

    private var style: CaptionStyle {
        viewModel.captionStyle(for: selectedSourceID)
    }

    private var previewText: String {
        viewModel.captionCues.first?.text ?? "Your caption preview text"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            sourcePicker
            previewCard
            presetGrid
            customization
        }
        .padding(18)
        .frame(width: 560)
        .background(ColorPalette.panelBackground)
    }

    private var header: some View {
        HStack {
            Label("Caption Styles", systemImage: "character.bubble")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button("Done") { dismiss() }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("captionStyles.done")
        }
    }

    private var sourcePicker: some View {
        HStack(spacing: 10) {
            Text("SOURCE")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Picker(
                "Source",
                selection: $selectedSourceID
            ) {
                Text("Default").tag(UUID?.none)
                ForEach(viewModel.captionSources) { asset in
                    Text(asset.name).tag(Optional(asset.id))
                }
            }
            .labelsHidden()
            .frame(maxWidth: 280)
            .accessibilityIdentifier("captionStyles.source")
            Spacer()
            Button("Reset") {
                Task { await viewModel.resetCaptionStyle(for: selectedSourceID) }
            }
            .buttonStyle(EditorButtonStyle())
            .accessibilityIdentifier("captionStyles.reset")
        }
    }

    private var previewCard: some View {
        ZStack {
            Color.black
            VStack(spacing: 0) {
                switch style.position {
                case .top:
                    previewCaption
                    Spacer(minLength: 0)
                case .center:
                    Spacer(minLength: 0)
                    previewCaption
                    Spacer(minLength: 0)
                case .bottom:
                    Spacer(minLength: 0)
                    previewCaption
                }
            }
            .padding(14)
        }
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ColorPalette.border))
        .accessibilityIdentifier("captionStyles.preview")
    }

    private var previewCaption: some View {
        Text(previewText)
            .font(
                Typography.captionOverlay(
                    size: 15 * style.effectiveFontScale,
                    weight: style.preset.fontWeight.swiftUIWeight
                )
            )
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(style.preset.usesBackground ? Color.black.opacity(0.65) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .shadow(color: style.preset.usesBackground ? .clear : .black.opacity(0.9), radius: 4)
            .scaleEffect(style.preset.isAnimated && isPreviewPulsing ? 1.05 : 1)
            .onChange(of: style.preset) { _, preset in
                guard preset.isAnimated else { return }
                withAnimation(.easeInOut(duration: 0.18).repeatForever(autoreverses: true)) {
                    isPreviewPulsing = true
                }
            }
    }

    private var presetGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PRESET")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                ForEach(CaptionStylePreset.allCases) { preset in
                    Button {
                        applyStyle { $0.preset = preset }
                    } label: {
                        VStack(spacing: 4) {
                            Text(preset.title)
                                .font(Typography.caption())
                                .foregroundStyle(
                                    style.preset == preset ? ColorPalette.onAccent : ColorPalette.textPrimary
                                )
                            if preset.isAnimated {
                                Text("Animated")
                                    .font(Typography.sectionHeader())
                                    .foregroundStyle(
                                        style.preset == preset
                                            ? ColorPalette.onAccent.opacity(0.8)
                                            : ColorPalette.textSecondary
                                    )
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(style.preset == preset ? ColorPalette.accent : ColorPalette.surfaceRaised)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(style.preset == preset ? Color.clear : ColorPalette.border)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("captionStyles.preset.\(preset.rawValue)")
                }
            }
        }
    }

    private var customization: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CUSTOMIZE")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Picker(
                "Position",
                selection: Binding(
                    get: { style.position },
                    set: { position in applyStyle { $0.position = position } }
                )
            ) {
                ForEach(CaptionPosition.allCases) { position in
                    Text(position.title).tag(position)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("captionStyles.position")
            HStack(spacing: 10) {
                Text("Size")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Slider(
                    value: Binding(
                        get: { style.fontScale },
                        set: { scale in applyStyle { $0.fontScale = scale } }
                    ),
                    in: CaptionStyle.fontScaleRange,
                    step: 0.1
                )
                .tint(ColorPalette.accent)
                .accessibilityIdentifier("captionStyles.size")
                Text(String(format: "%.1fx", style.normalizedFontScale))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
        }
    }

    private func applyStyle(_ change: (inout CaptionStyle) -> Void) {
        var updated = style
        change(&updated)
        Task { await viewModel.updateCaptionStyle(updated, for: selectedSourceID) }
    }
}
