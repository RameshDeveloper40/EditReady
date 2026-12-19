import AppKit
import AVFoundation
import QuartzCore

@MainActor
enum CaptionAnimation {
    static func makeCaptionLayer(
        captions: [CaptionCue],
        renderSize: CGSize,
        totalDuration: Double
    ) -> CALayer? {
        guard !captions.isEmpty, totalDuration > 0 else { return nil }

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(x: 40, y: 40, width: renderSize.width - 80, height: 96)
        textLayer.alignmentMode = .center
        textLayer.font = NSFont.systemFont(ofSize: 26, weight: .semibold)
        textLayer.fontSize = 26
        textLayer.foregroundColor = NSColor.white.cgColor
        textLayer.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
        textLayer.cornerRadius = 8
        textLayer.isWrapped = true

        let animation = CAKeyframeAnimation(keyPath: "string")
        animation.beginTime = AVCoreAnimationBeginTimeAtZero
        animation.duration = totalDuration
        animation.calculationMode = .discrete
        let segments = captionSegments(captions: captions, totalDuration: totalDuration)
        animation.values = segments.map(\.text)
        animation.keyTimes = segments.map { NSNumber(value: $0.time / totalDuration) }
        textLayer.add(animation, forKey: "captionText")
        return textLayer
    }

    private static func captionSegments(
        captions: [CaptionCue],
        totalDuration: Double
    ) -> [(time: Double, text: String)] {
        var segments: [(time: Double, text: String)] = [(0, "")]
        for caption in captions.sorted(by: { $0.range.start < $1.range.start }) {
            segments.append((min(max(caption.range.start, 0), totalDuration), caption.text))
            segments.append((min(max(caption.range.end, 0), totalDuration), ""))
        }
        segments.append((totalDuration, ""))
        segments.sort { $0.time < $1.time }

        var deduped: [(time: Double, text: String)] = []
        for segment in segments {
            if deduped.last?.time == segment.time {
                deduped[deduped.count - 1] = segment
            } else {
                deduped.append(segment)
            }
        }
        return deduped
    }
}
