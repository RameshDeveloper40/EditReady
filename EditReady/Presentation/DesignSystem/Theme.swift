import SwiftUI

// Design system colour proportion rule (60/30/10):
//
//   - 60% dominant colours — background surfaces and panels that frame content.
//     editorBackground, panelBackground, sidebarBackground, surfaceBackground,
//     surfaceRaised.
//   - 30% secondary colours — supporting text and accents used for labels and
//     foregrounds that sit beneath or beside primary backgrounds.
//     textPrimary, textSecondary, border, clipFill.
//   - 10% accent colours — high-visibility calls for key actions, highlights and
//     focal elements.
//     accent, onAccent, playhead, clipSelected.
//
enum ColorPalette {
    // ── Dominant (60%) ────────────────────────────────────────
    static let editorBackground = Color(red: 0.078, green: 0.082, blue: 0.094)
    static let panelBackground = Color(red: 0.090, green: 0.094, blue: 0.106)
    static let sidebarBackground = Color(red: 0.106, green: 0.110, blue: 0.125)
    static let surfaceBackground = Color(red: 0.125, green: 0.130, blue: 0.145)
    static let surfaceRaised = Color(red: 0.161, green: 0.169, blue: 0.188)

    // ── Secondary (30%) ───────────────────────────────────────
    static let textPrimary = Color(red: 0.949, green: 0.953, blue: 0.961)
    static let textSecondary = Color(red: 0.541, green: 0.561, blue: 0.596)
    static let border = Color(red: 0.208, green: 0.219, blue: 0.243)
    static let clipFill = Color(red: 0.165, green: 0.176, blue: 0.204)

    // ── Accent (10%) ──────────────────────────────────────────
    static let accent = Color(red: 0.639, green: 0.694, blue: 0.267)
    static let onAccent = Color(red: 0.078, green: 0.082, blue: 0.094)
    static let playhead = Color(red: 1.0, green: 0.302, blue: 0.302)
    static let clipSelected = Color(red: 0.361, green: 0.404, blue: 0.122)
}

enum Typography {
    static let bodyLineHeight: Double = 1.5
    static let headingLineHeight: Double = 1.2
    static let captionLineHeight: Double = 1.3

    static func heading() -> Font { .system(size: 15, weight: .semibold) }
    static func body() -> Font { .system(size: 13) }
    static func caption() -> Font { .system(size: 11) }
    static func mono() -> Font { .system(size: 12, design: .monospaced) }
    static func sectionHeader() -> Font { .system(size: 10, weight: .semibold) }
    static func captionOverlay(size: Double, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight)
    }
}

struct EditorButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.caption())
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(prominent ? ColorPalette.accent : ColorPalette.surfaceRaised)
            .foregroundStyle(prominent ? ColorPalette.onAccent : ColorPalette.textPrimary)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(prominent ? Color.clear : ColorPalette.border)
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
