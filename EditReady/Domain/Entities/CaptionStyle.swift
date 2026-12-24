import Foundation

nonisolated enum CaptionStyleError: LocalizedError {
    case unreadable(reason: String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let reason):
            return "Saved caption styles could not be read: \(reason)"
        }
    }
}

nonisolated enum CaptionStylePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case classic
    case bold
    case boxed
    case outline
    case wordPop
    case karaoke
    case highlight
    case neon
    case retro
    case minimal
    case speechBubble

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .bold: return "Bold"
        case .boxed: return "Boxed"
        case .outline: return "Outline"
        case .wordPop: return "Word Pop"
        case .karaoke: return "Karaoke"
        case .highlight: return "Highlight"
        case .neon: return "Neon"
        case .retro: return "Retro"
        case .minimal: return "Minimal"
        case .speechBubble: return "Speech Bubble"
        }
    }

    var isAnimated: Bool {
        self == .wordPop || self == .karaoke
    }

    var fontWeight: CaptionFontWeight {
        switch self {
        case .classic: return .medium
        case .bold, .wordPop, .karaoke, .highlight: return .bold
        case .boxed, .outline, .neon, .speechBubble: return .heavy
        case .retro, .minimal: return .medium
        }
    }

    var usesBackground: Bool {
        switch self {
        case .outline: return false
        case .minimal: return false
        default: return true
        }
    }

    var fontScaleMultiplier: Double {
        switch self {
        case .bold: return 1.1
        case .boxed: return 1.0
        case .wordPop: return 1.15
        case .karaoke: return 1.2
        case .highlight: return 1.1
        case .neon: return 1.05
        case .retro: return 0.95
        case .minimal: return 0.9
        case .speechBubble: return 1.0
        default: return 1.0
        }
    }
}

nonisolated enum CaptionFontWeight: String, CaseIterable, Codable, Sendable {
    case medium
    case bold
    case heavy
}

nonisolated enum CaptionPosition: String, CaseIterable, Identifiable, Codable, Sendable {
    case top
    case center
    case bottom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .top: return "Top"
        case .center: return "Center"
        case .bottom: return "Bottom"
        }
    }

    var verticalAnchor: Double {
        switch self {
        case .top: return 0.88
        case .center: return 0.5
        case .bottom: return 0.08
        }
    }
}

nonisolated struct CaptionStyle: Equatable, Codable, Sendable {
    static let fontScaleRange = 0.5...2.0

    var preset: CaptionStylePreset
    var position: CaptionPosition
    var fontScale: Double

    init(
        preset: CaptionStylePreset = .classic,
        position: CaptionPosition = .bottom,
        fontScale: Double = 1.0
    ) {
        self.preset = preset
        self.position = position
        self.fontScale = fontScale
    }

    static let `default` = CaptionStyle()

    var normalizedFontScale: Double {
        min(max(fontScale, Self.fontScaleRange.lowerBound), Self.fontScaleRange.upperBound)
    }

    var effectiveFontScale: Double {
        normalizedFontScale * preset.fontScaleMultiplier
    }
}

nonisolated struct CaptionStyleSettings: Equatable, Codable, Sendable {
    var defaultStyle: CaptionStyle
    var sourceStyles: [UUID: CaptionStyle]

    init(defaultStyle: CaptionStyle = .default, sourceStyles: [UUID: CaptionStyle] = [:]) {
        self.defaultStyle = defaultStyle
        self.sourceStyles = sourceStyles
    }

    func style(for sourceID: UUID?) -> CaptionStyle {
        guard let sourceID else { return defaultStyle }
        return sourceStyles[sourceID] ?? defaultStyle
    }

    mutating func setStyle(_ style: CaptionStyle, for sourceID: UUID?) {
        if let sourceID {
            sourceStyles[sourceID] = style
        } else {
            defaultStyle = style
        }
    }

    mutating func resetStyle(for sourceID: UUID?) {
        if let sourceID {
            sourceStyles[sourceID] = nil
        } else {
            defaultStyle = .default
        }
    }
}
