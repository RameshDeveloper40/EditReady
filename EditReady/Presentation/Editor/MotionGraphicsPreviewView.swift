import SwiftUI

struct MotionGraphicsPreviewView: View {
    let template: MotionGraphicsTemplate

    var body: some View {
        GeometryReader { proxy in
            let frames = MotionGraphicsLayout.displayFrames(for: template.style, in: proxy.size)
            let headlineSize = max(10, frames.headline.height * 0.55)
            let subheadlineSize = max(8, frames.subheadline.height * 0.5)
            ZStack(alignment: .topLeading) {
                Color.clear
                Rectangle()
                    .fill(color(template.accentColor))
                    .frame(width: frames.accentBar.width, height: frames.accentBar.height)
                    .offset(x: frames.accentBar.minX, y: frames.accentBar.minY)
                Text(template.headline)
                    .font(Typography.captionOverlay(size: Double(headlineSize), weight: .bold))
                    .foregroundStyle(color(template.textColor))
                    .lineLimit(2)
                    .frame(width: frames.headline.width, height: frames.headline.height, alignment: .topLeading)
                    .offset(x: frames.headline.minX, y: frames.headline.minY)
                Text(template.subheadline)
                    .font(Typography.captionOverlay(size: Double(subheadlineSize), weight: .medium))
                    .foregroundStyle(color(template.textColor).opacity(0.8))
                    .lineLimit(2)
                    .frame(width: frames.subheadline.width, height: frames.subheadline.height, alignment: .topLeading)
                    .offset(x: frames.subheadline.minX, y: frames.subheadline.minY)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(template.style.displayName): \(template.headline), \(template.subheadline)")
    }

    private func color(_ rgba: RGBAColor) -> Color {
        Color(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}
