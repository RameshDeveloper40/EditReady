import AppKit
import CoreGraphics
import Foundation

@MainActor
enum MotionGraphicsFrameRenderer {
    static func draw(
        titles: [MotionGraphicsTemplate],
        at time: Double,
        in context: CGContext,
        size: CGSize
    ) {
        context.clear(CGRect(origin: .zero, size: size))
        guard !titles.isEmpty, size.width > 0, size.height > 0 else { return }

        let graphicsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphicsContext
        defer { NSGraphicsContext.restoreGraphicsState() }

        for title in titles {
            let opacity = opacity(for: title, at: time)
            guard opacity > 0 else { continue }
            draw(title, opacity: opacity, in: size)
        }
    }

    static func opacity(for title: MotionGraphicsTemplate, at time: Double) -> Double {
        guard title.timelineRange.contains(time) else { return 0 }
        let duration = max(title.duration, 0.0001)
        let relative = (time - title.timelineStart) / duration
        let fadeFraction = min(0.2, 0.25 / duration)
        guard fadeFraction > 0 else { return 1 }
        if relative < fadeFraction {
            return relative / fadeFraction
        }
        if relative > 1 - fadeFraction {
            return (1 - relative) / fadeFraction
        }
        return 1
    }

    private static func draw(_ title: MotionGraphicsTemplate, opacity: Double, in size: CGSize) {
        let frames = MotionGraphicsLayout.frames(for: title.style, in: size)

        let accentColor = nsColor(title.accentColor.withAlpha(title.accentColor.alpha * opacity))
        let accentPath = NSBezierPath(
            roundedRect: frames.accentBar,
            xRadius: min(3, frames.accentBar.height / 2),
            yRadius: min(3, frames.accentBar.height / 2)
        )
        accentColor.setFill()
        accentPath.fill()

        drawText(
            title.headline,
            in: frames.headline,
            fontSize: max(10, frames.headline.height * 0.55),
            weight: .bold,
            color: nsColor(title.textColor.withAlpha(opacity))
        )
        drawText(
            title.subheadline,
            in: frames.subheadline,
            fontSize: max(8, frames.subheadline.height * 0.5),
            weight: .medium,
            color: nsColor(title.textColor.withAlpha(title.textColor.alpha * 0.8 * opacity))
        )
    }

    private static func drawText(
        _ text: String,
        in frame: CGRect,
        fontSize: CGFloat,
        weight: NSFont.Weight,
        color: NSColor
    ) {
        guard !text.isEmpty, frame.width > 0, frame.height > 0 else { return }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        NSAttributedString(string: text, attributes: attributes).draw(
            with: frame,
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        )
    }

    private static func nsColor(_ color: RGBAColor) -> NSColor {
        NSColor(
            srgbRed: color.red,
            green: color.green,
            blue: color.blue,
            alpha: color.alpha
        )
    }
}
