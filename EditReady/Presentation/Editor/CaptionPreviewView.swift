import SwiftUI

extension CaptionFontWeight {
    var swiftUIWeight: Font.Weight {
        switch self {
        case .medium: return .medium
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}

struct CaptionPreviewView: View {
    let cue: CaptionCue
    let style: CaptionStyle

    @State private var isPulsing = false

    var body: some View {
        VStack(spacing: 0) {
            switch style.position {
            case .top:
                caption
                Spacer(minLength: 0)
            case .center:
                Spacer(minLength: 0)
                caption
                Spacer(minLength: 0)
            case .bottom:
                Spacer(minLength: 0)
                caption
            }
        }
        .padding(16)
        .allowsHitTesting(false)
        .animation(.spring(duration: 0.2), value: cue.text)
    }

    private var caption: some View {
        Text(cue.text)
            .font(
                Typography.captionOverlay(
                    size: 14 * style.effectiveFontScale,
                    weight: style.preset.fontWeight.swiftUIWeight
                )
            )
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(style.preset.usesBackground ? Color.black.opacity(0.65) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .shadow(
                color: style.preset.usesBackground ? .clear : .black.opacity(0.9),
                radius: 4
            )
            .scaleEffect(style.preset.isAnimated && isPulsing ? 1.05 : 1)
            .onAppear {
                guard style.preset.isAnimated else { return }
                withAnimation(.easeInOut(duration: 0.18).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
    }
}
