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

        let visibleDuration = max(0.01, end - start)
        let textFrame = CGRect(x: margin, y: originY, width: layerWidth, height: layerHeight)
        let container: CALayer
        if style.preset == .wordPop {
            container = makeWordPopLayer(
                text: cue.text,
                frame: textFrame,
                fontSize: fontSize,
                weight: nsWeight(style.preset.fontWeight),
                start: start,
                visibleDuration: visibleDuration
            )
        } else {
            container = makeTextLayer(
                text: cue.text,
                frame: textFrame,
                fontSize: fontSize,
                weight: nsWeight(style.preset.fontWeight),
                preset: style.preset
            )
        }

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
        container.add(visibility, forKey: "captionVisibility")
        return container
    }

    private static func makeTextLayer(
        text: String,
        frame: CGRect,
        fontSize: CGFloat,
        weight: NSFont.Weight,
        preset: CaptionStylePreset
    ) -> CATextLayer {
        let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        let textLayer = CATextLayer()
        textLayer.frame = frame
        textLayer.alignmentMode = .center
        textLayer.font = font
        textLayer.fontSize = fontSize
        textLayer.foregroundColor = NSColor.white.cgColor
        textLayer.isWrapped = true
        textLayer.truncationMode = .end
        textLayer.cornerRadius = 8
        textLayer.contentsScale = 1
        if preset == .outline {
            textLayer.string = NSAttributedString(
                string: text,
                attributes: [
                    .font: font,
                    .foregroundColor: NSColor.white,
                    .strokeColor: NSColor.black,
                    .strokeWidth: -3.5
                ]
            )
            textLayer.backgroundColor = nil
            textLayer.shadowOpacity = 0
        } else {
            textLayer.string = text
            textLayer.backgroundColor = preset.usesBackground
                ? NSColor.black.withAlphaComponent(0.65).cgColor
                : nil
            textLayer.shadowOpacity = preset.usesBackground ? 0 : 0.9
            textLayer.shadowRadius = 4
            textLayer.shadowOffset = .zero
        }
        return textLayer
    }

    private static func makeWordPopLayer(
        text: String,
        frame: CGRect,
        fontSize: CGFloat,
        weight: NSFont.Weight,
        start: Double,
        visibleDuration: Double
    ) -> CALayer {
        let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        let container = CALayer()
        container.frame = frame
        container.cornerRadius = 8
        container.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
        let words = text.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return container }
        let spacing = fontSize * 0.3
        let widths = words.map { word in
            (word as NSString).size(withAttributes: [.font: font]).width
        }
        let totalWidth = widths.reduce(0, +) + spacing * CGFloat(words.count - 1)
        let lineHeight = fontSize * 1.3
        let stagger = min(0.12, visibleDuration / Double(max(1, words.count)))
        var cursorX = frame.midX - totalWidth / 2
        for (index, word) in words.enumerated() {
            let wordLayer = CATextLayer()
            wordLayer.contentsScale = 1
            wordLayer.string = word
            wordLayer.font = font
            wordLayer.fontSize = fontSize
            wordLayer.foregroundColor = NSColor.white.cgColor
            wordLayer.alignmentMode = .left
            wordLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            wordLayer.bounds = CGRect(x: 0, y: 0, width: widths[index], height: lineHeight)
            wordLayer.position = CGPoint(
                x: cursorX + widths[index] / 2 - frame.minX,
                y: frame.height / 2
            )
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.beginTime = AVCoreAnimationBeginTimeAtZero + start + stagger * Double(index)
            pop.duration = 0.22
            pop.values = [0.5, 1.15, 1.0]
            pop.keyTimes = [0, 0.6, 1]
            pop.fillMode = .backwards
            pop.isRemovedOnCompletion = false
            wordLayer.add(pop, forKey: "wordPop")
            container.addSublayer(wordLayer)
            cursorX += widths[index] + spacing
        }
        return container
    }

    private static func nsWeight(_ weight: CaptionFontWeight) -> NSFont.Weight {
        switch weight {
        case .medium: return .medium
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}
