import CoreGraphics
import Foundation

nonisolated struct RGBAColor: Equatable, Codable, Sendable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }

    func withAlpha(_ alpha: Double) -> RGBAColor {
        RGBAColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    static let white = RGBAColor(red: 1, green: 1, blue: 1)
    static let accent = RGBAColor(red: 0.639, green: 0.694, blue: 0.267)
    static let ink = RGBAColor(red: 0.078, green: 0.082, blue: 0.094)
}

nonisolated enum TitleColor: String, CaseIterable, Sendable {
    case white
    case black
    case red
    case orange
    case yellow
    case green
    case blue
    case purple
    case pink

    var rgba: RGBAColor {
        switch self {
        case .white: return .white
        case .black: return RGBAColor(red: 0, green: 0, blue: 0)
        case .red: return RGBAColor(red: 0.902, green: 0.298, blue: 0.235)
        case .orange: return RGBAColor(red: 0.961, green: 0.62, blue: 0.043)
        case .yellow: return RGBAColor(red: 0.98, green: 0.82, blue: 0.353)
        case .green: return RGBAColor(red: 0.333, green: 0.655, blue: 0.404)
        case .blue: return RGBAColor(red: 0.295, green: 0.569, blue: 0.827)
        case .purple: return RGBAColor(red: 0.608, green: 0.459, blue: 0.792)
        case .pink: return RGBAColor(red: 0.914, green: 0.494, blue: 0.682)
        }
    }
}

nonisolated enum MotionGraphicsStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case lowerThird
    case title
    case dataCard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lowerThird: return "Lower Third"
        case .title: return "Title"
        case .dataCard: return "Data Card"
        }
    }

    var defaultHeadline: String {
        switch self {
        case .lowerThird: return "Jane Doe"
        case .title: return "Chapter One"
        case .dataCard: return "42%"
        }
    }

    var defaultSubheadline: String {
        switch self {
        case .lowerThird: return "Director of Photography"
        case .title: return "A short film"
        case .dataCard: return "Faster than last quarter"
        }
    }
}

nonisolated struct MotionGraphicsTemplate: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    var style: MotionGraphicsStyle
    var headline: String
    var subheadline: String
    var accentColor: RGBAColor
    var textColor: RGBAColor
    var timelineStart: Double
    var duration: Double

    init(
        id: UUID = UUID(),
        style: MotionGraphicsStyle,
        headline: String? = nil,
        subheadline: String? = nil,
        accentColor: RGBAColor = .accent,
        textColor: RGBAColor = .white,
        timelineStart: Double,
        duration: Double = 3
    ) {
        self.id = id
        self.style = style
        self.headline = headline ?? style.defaultHeadline
        self.subheadline = subheadline ?? style.defaultSubheadline
        self.accentColor = accentColor
        self.textColor = textColor
        self.timelineStart = max(0, timelineStart)
        self.duration = max(0.1, duration)
    }

    var timelineRange: TimeRange {
        TimeRange(start: timelineStart, duration: duration)
    }
}

nonisolated enum MotionGraphicsLayout {
    struct Frames: Equatable, Sendable {
        let accentBar: CGRect
        let headline: CGRect
        let subheadline: CGRect
    }

    static func frames(for style: MotionGraphicsStyle, in size: CGSize) -> Frames {
        let margin = min(size.width, size.height) * 0.06
        switch style {
        case .lowerThird:
            let blockWidth = size.width * 0.5
            let blockHeight = size.height * 0.16
            let originY = size.height * 0.12
            return Frames(
                accentBar: CGRect(x: margin, y: originY, width: max(4, size.width * 0.008), height: blockHeight),
                headline: CGRect(
                    x: margin + size.width * 0.02,
                    y: originY + blockHeight * 0.42,
                    width: blockWidth,
                    height: blockHeight * 0.5
                ),
                subheadline: CGRect(
                    x: margin + size.width * 0.02,
                    y: originY,
                    width: blockWidth,
                    height: blockHeight * 0.4
                )
            )
        case .title:
            let blockWidth = size.width * 0.7
            let blockHeight = size.height * 0.2
            let originX = (size.width - blockWidth) / 2
            let originY = (size.height - blockHeight) / 2
            return Frames(
                accentBar: CGRect(
                    x: (size.width - size.width * 0.1) / 2,
                    y: originY + blockHeight,
                    width: size.width * 0.1,
                    height: max(3, size.height * 0.006)
                ),
                headline: CGRect(x: originX, y: originY + blockHeight * 0.5, width: blockWidth, height: blockHeight * 0.45),
                subheadline: CGRect(x: originX, y: originY, width: blockWidth, height: blockHeight * 0.4)
            )
        case .dataCard:
            let cardWidth = size.width * 0.3
            let cardHeight = size.height * 0.22
            let originX = size.width - cardWidth - margin
            let originY = size.height - cardHeight - margin
            return Frames(
                accentBar: CGRect(x: originX, y: originY, width: cardWidth, height: max(3, size.height * 0.008)),
                headline: CGRect(
                    x: originX + cardWidth * 0.06,
                    y: originY + cardHeight * 0.35,
                    width: cardWidth * 0.88,
                    height: cardHeight * 0.55
                ),
                subheadline: CGRect(
                    x: originX + cardWidth * 0.06,
                    y: originY + cardHeight * 0.08,
                    width: cardWidth * 0.88,
                    height: cardHeight * 0.3
                )
            )
        }
    }

    static func displayFrames(for style: MotionGraphicsStyle, in size: CGSize) -> Frames {
        let frames = frames(for: style, in: size)
        return Frames(
            accentBar: flipped(frames.accentBar, in: size),
            headline: flipped(frames.headline, in: size),
            subheadline: flipped(frames.subheadline, in: size)
        )
    }

    private static func flipped(_ rect: CGRect, in size: CGSize) -> CGRect {
        CGRect(
            x: rect.minX,
            y: size.height - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}
