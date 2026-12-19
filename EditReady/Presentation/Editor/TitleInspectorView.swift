import AppKit
import SwiftUI

struct TitleInspectorView: View {
    let editorViewModel: EditorViewModel

    @State private var headline = ""
    @State private var subheadline = ""
    @State private var accentColor = Color.white
    @State private var textColor = Color.white
    @State private var duration = 3.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if editorViewModel.selectedTitle != nil {
                    editor
                } else {
                    emptyState
                }
            }
            .padding(12)
        }
        .background(ColorPalette.sidebarBackground)
        .onAppear(perform: loadDraft)
        .onChange(of: editorViewModel.selectedTitle) { _, _ in loadDraft() }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TITLE")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            TextField("Headline", text: $headline)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("title.headline")
            TextField("Subheadline", text: $subheadline)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("title.subheadline")
            ColorPicker("Accent", selection: $accentColor, supportsOpacity: false)
                .accessibilityIdentifier("title.accentColor")
            ColorPicker("Text", selection: $textColor, supportsOpacity: false)
                .accessibilityIdentifier("title.textColor")
            HStack {
                Text("Duration")
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Slider(value: $duration, in: 0.5...15, step: 0.5)
                    .tint(ColorPalette.accent)
            }
            HStack {
                Spacer()
                Button("Apply") { apply() }
                    .buttonStyle(EditorButtonStyle(prominent: true))
                    .accessibilityIdentifier("title.apply")
            }
            if let preview = editorViewModel.selectedTitle {
                MotionGraphicsPreviewView(template: preview)
                    .frame(height: 120)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TITLES")
                .font(Typography.sectionHeader())
                .foregroundStyle(ColorPalette.textSecondary)
            Text("Add a title at the playhead, then select it on the timeline to edit its text and colors.")
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
            ForEach(MotionGraphicsStyle.allCases) { style in
                Button(style.displayName) {
                    Task { await editorViewModel.addTitle(style: style) }
                }
                .buttonStyle(EditorButtonStyle())
            }
        }
    }

    private func loadDraft() {
        guard let title = editorViewModel.selectedTitle else { return }
        headline = title.headline
        subheadline = title.subheadline
        accentColor = color(title.accentColor)
        textColor = color(title.textColor)
        duration = title.duration
    }

    private func apply() {
        guard var title = editorViewModel.selectedTitle else { return }
        title.headline = headline
        title.subheadline = subheadline
        title.accentColor = rgba(accentColor)
        title.textColor = rgba(textColor)
        title.duration = duration
        Task { await editorViewModel.applyTitleEdits(title) }
    }

    private func color(_ rgba: RGBAColor) -> Color {
        Color(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }

    private func rgba(_ color: Color) -> RGBAColor {
        let nsColor = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.white
        return RGBAColor(
            red: Double(nsColor.redComponent),
            green: Double(nsColor.greenComponent),
            blue: Double(nsColor.blueComponent),
            alpha: Double(nsColor.alphaComponent)
        )
    }
}
