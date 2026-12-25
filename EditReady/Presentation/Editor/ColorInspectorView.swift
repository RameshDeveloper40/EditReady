import SwiftUI
import UniformTypeIdentifiers

struct ColorInspectorView: View {
    let editorViewModel: EditorViewModel

    @State private var showingLUTImporter = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("COLOR")
                    .font(Typography.sectionHeader())
                    .foregroundStyle(ColorPalette.textSecondary)
                if let clipID = editorViewModel.selectedClipID {
                    controls(forClipID: clipID)
                } else {
                    Text("Select a video clip on the timeline to grade it.")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                }
            }
            .padding(12)
        }
        .background(ColorPalette.sidebarBackground)
    }

    private func controls(forClipID clipID: UUID) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PRESETS")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(ColorCorrectionPreset.allCases) { preset in
                    Button(preset.displayName) {
                        Task { await editorViewModel.applyColorCorrectionPreset(preset) }
                    }
                    .buttonStyle(EditorButtonStyle())
                    .disabled(editorViewModel.selectedClipCorrection == preset.correction)
                    .accessibilityIdentifier("color.preset.\(preset.rawValue)")
                }
            }
            Text("LUT")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            if let lut = editorViewModel.selectedClipLUT {
                HStack {
                    Text(lut.title?.isEmpty == false ? lut.title! : "Custom LUT \(lut.size)^3")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Button("Clear") {
                        Task { await editorViewModel.clearLUT(forClipID: clipID) }
                    }
                    .buttonStyle(EditorButtonStyle())
                    .accessibilityIdentifier("color.clearLUT")
                }
            } else {
                Text("No LUT applied. Import a .cube file to grade this clip.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            Button("Import .cube...") { showingLUTImporter = true }
                .buttonStyle(EditorButtonStyle())
                .accessibilityIdentifier("color.importLUT")
            slider("Exposure", range: ColorCorrection.exposureRange, keyPath: \.exposure, clipID: clipID)
            slider("Contrast", range: ColorCorrection.contrastRange, keyPath: \.contrast, clipID: clipID)
            slider("Saturation", range: ColorCorrection.saturationRange, keyPath: \.saturation, clipID: clipID)
            slider("Temperature", range: ColorCorrection.temperatureRange, keyPath: \.temperature, clipID: clipID)
            HStack {
                Spacer()
                Button("Reset") {
                    Task { await editorViewModel.resetColorCorrection(forClipID: clipID) }
                }
                .buttonStyle(EditorButtonStyle())
                .disabled(editorViewModel.selectedClipCorrection.isNeutral)
                .accessibilityIdentifier("color.reset")
            }
            Text("SCOPE")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            if let scope = editorViewModel.selectedClipScope, !scope.luminanceHistogram.isEmpty {
                scopeHistogram(scope.luminanceHistogram)
                Text(String(format: "R %.2f  G %.2f  B %.2f", scope.meanRed, scope.meanGreen, scope.meanBlue))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textSecondary)
                    .accessibilityIdentifier("color.scopeReadout")
            } else {
                Text("Sample the frame at the playhead to see its luminance scope.")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
            }
            Button("Sample Frame") {
                Task { await editorViewModel.measureSelectedClipScope() }
            }
            .buttonStyle(EditorButtonStyle())
            .accessibilityIdentifier("color.sampleScope")
        }
        .fileImporter(
            isPresented: $showingLUTImporter,
            allowedContentTypes: [UTType(filenameExtension: "cube") ?? .plainText]
        ) { result in
            if case .success(let url) = result {
                Task { await editorViewModel.importLUT(from: url) }
            }
        }
    }

    private func scopeHistogram(_ histogram: [Double]) -> some View {
        Canvas { context, size in
            guard let peak = histogram.max(), peak > 0 else { return }
            let barWidth = size.width / CGFloat(histogram.count)
            var path = Path()
            for (index, value) in histogram.enumerated() {
                let barHeight = CGFloat(value / peak) * size.height
                path.addPath(Path(CGRect(
                    x: CGFloat(index) * barWidth,
                    y: size.height - barHeight,
                    width: max(barWidth - 1, 0),
                    height: barHeight
                )))
            }
            context.fill(path, with: .color(ColorPalette.accent))
        }
        .frame(height: 56)
        .background(ColorPalette.panelBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Luminance histogram, \(histogram.count) buckets")
        .accessibilityIdentifier("color.scopeHistogram")
    }

    private func slider(
        _ title: String,
        range: ClosedRange<Double>,
        keyPath: WritableKeyPath<ColorCorrection, Double>,
        clipID: UUID
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Spacer()
                Text(String(format: "%.2f", editorViewModel.selectedClipCorrection[keyPath: keyPath]))
                    .font(Typography.mono())
                    .foregroundStyle(ColorPalette.textPrimary)
            }
            Slider(
                value: binding(keyPath: keyPath, clipID: clipID),
                in: range,
                onEditingChanged: { isEditing in
                    if !isEditing {
                        Task { await editorViewModel.commitColorCorrection() }
                    }
                }
            )
            .tint(ColorPalette.accent)
            .accessibilityLabel(title)
        }
    }

    private func binding(
        keyPath: WritableKeyPath<ColorCorrection, Double>,
        clipID: UUID
    ) -> Binding<Double> {
        Binding(
            get: { editorViewModel.selectedClipCorrection[keyPath: keyPath] },
            set: { newValue in
                var correction = editorViewModel.selectedClipCorrection
                correction[keyPath: keyPath] = newValue
                editorViewModel.adjustColorCorrection(correction, forClipID: clipID)
            }
        )
    }
}
