import AVFoundation
import QuartzCore

@MainActor
enum TimelineOverlayAnimation {
    static func makeTool(
        captions: [CaptionCue],
        captionStyles: CaptionStyleSettings,
        titles: [MotionGraphicsTemplate],
        renderSize: CGSize,
        totalDuration: Double
    ) -> AVVideoCompositionCoreAnimationTool? {
        guard totalDuration > 0, !captions.isEmpty || !titles.isEmpty else { return nil }

        let parentLayer = CALayer()
        let videoLayer = CALayer()
        parentLayer.frame = CGRect(origin: .zero, size: renderSize)
        videoLayer.frame = parentLayer.bounds
        parentLayer.addSublayer(videoLayer)

        for captionLayer in CaptionAnimation.makeCaptionLayers(
            captions: captions,
            styles: captionStyles,
            renderSize: renderSize,
            totalDuration: totalDuration
        ) {
            parentLayer.addSublayer(captionLayer)
        }
        for titleLayer in MotionGraphicsAnimation.makeTitleLayers(
            titles: titles,
            renderSize: renderSize,
            totalDuration: totalDuration
        ) {
            parentLayer.addSublayer(titleLayer)
        }

        let toolConfiguration = AVVideoCompositionCoreAnimationTool.Configuration(
            postProcessingAsVideoLayers: [videoLayer],
            containingLayer: parentLayer
        )
        return AVVideoCompositionCoreAnimationTool(configuration: toolConfiguration)
    }
}
