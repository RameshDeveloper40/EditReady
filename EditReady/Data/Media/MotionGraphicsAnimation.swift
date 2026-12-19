import AppKit
import AVFoundation
import QuartzCore

@MainActor
enum MotionGraphicsAnimation {
    static func makeTitleLayers(
        titles: [MotionGraphicsTemplate],
        renderSize: CGSize,
        totalDuration: Double
    ) -> [CALayer] {
        titles.compactMap { title -> CALayer? in
            guard totalDuration > 0,
                  title.timelineStart < totalDuration,
                  title.timelineRange.end > 0 else { return nil }
            let frames = MotionGraphicsLayout.frames(for: title.style, in: renderSize)

            let container = CALayer()
            container.frame = CGRect(origin: .zero, size: renderSize)
            container.opacity = 0

            let accentLayer = CALayer()
            accentLayer.frame = frames.accentBar
            accentLayer.backgroundColor = nsColor(title.accentColor).cgColor
            accentLayer.cornerRadius = min(3, frames.accentBar.height / 2)
            container.addSublayer(accentLayer)

            let headlineLayer = makeTextLayer(
                text: title.headline,
                frame: frames.headline,
                fontSize: max(10, frames.headline.height * 0.55),
                weight: .bold,
                color: nsColor(title.textColor)
            )
            container.addSublayer(headlineLayer)

            let subheadlineLayer = makeTextLayer(
                text: title.subheadline,
                frame: frames.subheadline,
                fontSize: max(8, frames.subheadline.height * 0.5),
                weight: .medium,
                color: nsColor(title.textColor.withAlpha(0.8))
            )
            container.addSublayer(subheadlineLayer)

            let fadeFraction = min(0.2, 0.25 / title.duration)
            let visibility = CAKeyframeAnimation(keyPath: "opacity")
            visibility.beginTime = AVCoreAnimationBeginTimeAtZero + title.timelineStart
            visibility.duration = title.duration
            visibility.values = [0, 1, 1, 0]
            visibility.keyTimes = [0, NSNumber(value: fadeFraction), NSNumber(value: 1 - fadeFraction), 1]
            visibility.fillMode = .both
            visibility.isRemovedOnCompletion = false
            container.add(visibility, forKey: "titleVisibility")

            return container
        }
    }

    private static func makeTextLayer(
        text: String,
        frame: CGRect,
        fontSize: CGFloat,
        weight: NSFont.Weight,
        color: NSColor
    ) -> CATextLayer {
        let textLayer = CATextLayer()
        textLayer.frame = frame
        textLayer.string = text
        textLayer.font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        textLayer.fontSize = fontSize
        textLayer.foregroundColor = color.cgColor
        textLayer.alignmentMode = .left
        textLayer.isWrapped = true
        textLayer.truncationMode = .end
        textLayer.contentsScale = 1
        return textLayer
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
