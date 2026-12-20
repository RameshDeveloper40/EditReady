import AppKit
import AVFoundation
import QuartzCore

@MainActor
enum CaptionAnimation {
    static func makeCaptionLayers(
        captions: [CaptionCue],
        styles: CaptionStyleSettings,
        renderSize: CGSize,
        totalDuration: Double
    ) -> [CALayer] {
        guard totalDuration > 0 else { return [] }
        return captions.compactMap { cue in
            makeCaptionLayer(
                cue: cue,
                style: styles.style(for: cue.sourceAssetID),
                renderSize: renderSize,
                totalDuration: totalDuration
            )
        }
    }

    private static func makeCaptionLayer(
        cue: CaptionCue,
        style: CaptionStyle,
        renderSize: CGSize,
        totalDuration: Double
    ) -> CALayer? {
        let start = max(0, cue.range.start)
        let end = min(totalDuration, cue.range.end)
        guard end > start else { return nil }

        let fontSize = max(10, renderSize.height * 0.04 * style.effectiveFontScale)
        let margin = renderSize.width * 0.04
        let layerWidth = renderSize.width - margin * 2
        let layerHeight = fontSize * 2.6
        let anchorY = style.position.verticalAnchor * renderSize.height
        let originY: CGFloat
        switch style.position {
        case .bottom: originY = anchorY
        case .center: originY = anchorY - layerHeight / 2
        case .top: originY = anchorY - layerHeight
        }

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(x: margin, y: originY, width: layerWidth, height: layerHeight)
        textLayer.string = cue.text
        textLayer.alignmentMode = .center
        textLayer.font = NSFont.systemFont(ofSize: fontSize, weight: nsWeight(style.preset.fontWeight))
        textLayer.fontSize = fontSize
        textLayer.foregroundColor = NSColor.white.cgColor
        textLayer.isWrapped = true
        textLayer.truncationMode = .end
        textLayer.cornerRadius = 8
        textLayer.backgroundColor = style.preset.usesBackground
            ? NSColor.black.withAlphaComponent(0.65).cgColor
            : nil
        textLayer.shadowOpacity = style.preset.usesBackground ? 0 : 0.9
        textLayer.shadowRadius = 4
        textLayer.shadowOffset = .zero
        textLayer.contentsScale = 1

        let visibleDuration = max(0.01, end - start)
        let fadeDuration = min(0.15, visibleDuration / 4)
        let visibility = CAKeyframeAnimation(keyPath: "opacity")
        visibility.beginTime = AVCoreAnimationBeginTimeAtZero + start
        visibility.duration = visibleDuration
        visibility.values = [0, 1, 1, 0]
        visibility.keyTimes = [
            0,
            NSNumber(value: fadeDuration / visibleDuration),
            NSNumber(value: 1 - fadeDuration / visibleDuration),
            1
        ]
        visibility.fillMode = .both
        visibility.isRemovedOnCompletion = false
        textLayer.add(visibility, forKey: "captionVisibility")

        if style.preset.isAnimated {
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.beginTime = AVCoreAnimationBeginTimeAtZero + start
            pop.duration = 0.25
            pop.values = [0.82, 1.06, 1.0]
            pop.keyTimes = [0, 0.6, 1]
            pop.fillMode = .both
            pop.isRemovedOnCompletion = false
            textLayer.add(pop, forKey: "captionPop")
        }
        return textLayer
    }

    private static func nsWeight(_ weight: CaptionFontWeight) -> NSFont.Weight {
        switch weight {
        case .medium: return .medium
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}
