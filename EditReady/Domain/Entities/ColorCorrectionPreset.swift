import Foundation

nonisolated enum ColorCorrectionPreset: String, CaseIterable, Identifiable, Sendable {
    case balanced
    case cinematic
    case vivid
    case warm
    case cool
    case bright
    case muted

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .balanced: return "Balanced"
        case .cinematic: return "Cinematic"
        case .vivid: return "Vivid"
        case .warm: return "Warm"
        case .cool: return "Cool"
        case .bright: return "Bright"
        case .muted: return "Muted"
        }
    }

    var correction: ColorCorrection {
        switch self {
        case .balanced:
            ColorCorrection(exposure: 0.05, contrast: 1.12, saturation: 1.10, temperature: 0)
        case .cinematic:
            ColorCorrection(exposure: -0.15, contrast: 1.30, saturation: 0.82, temperature: -18)
        case .vivid:
            ColorCorrection(exposure: 0.10, contrast: 1.18, saturation: 1.40, temperature: 5)
        case .warm:
            ColorCorrection(exposure: 0.05, contrast: 1.05, saturation: 1.12, temperature: 35)
        case .cool:
            ColorCorrection(exposure: 0.00, contrast: 1.08, saturation: 0.95, temperature: -35)
        case .bright:
            ColorCorrection(exposure: 0.45, contrast: 1.05, saturation: 1.05, temperature: 0)
        case .muted:
            ColorCorrection(exposure: 0.00, contrast: 0.85, saturation: 0.65, temperature: 0)
        }
    }

    static func matched(in text: String) -> ColorCorrectionPreset? {
        let normalizedText = text.lowercased()
        if normalizedText.contains("cinematic") || normalizedText.contains("film look") || normalizedText.contains("movie look") {
            return .cinematic
        }
        if normalizedText.contains("vivid") || normalizedText.contains("punchy") {
            return .vivid
        }
        if normalizedText.contains("muted") || normalizedText.contains("faded") {
            return .muted
        }
        if normalizedText.contains("warm") {
            return .warm
        }
        if normalizedText.contains("cool") || normalizedText.contains("cold look") {
            return .cool
        }
        if normalizedText.contains("bright") {
            return .bright
        }
        return nil
    }

    static func requestsColorCorrection(in text: String) -> Bool {
        let normalizedText = text.lowercased()
        let correctionPhrases = [
            "color correction", "colour correction",
            "color correct", "colour correct",
            "color grade", "colour grade", "color grading",
            "grade the color", "grade the colour"
        ]
        if correctionPhrases.contains(where: { normalizedText.contains($0) }) {
            return true
        }
        if matched(in: normalizedText) != nil,
           normalizedText.contains("color") || normalizedText.contains("colour")
            || normalizedText.contains("grade") || normalizedText.contains("look") {
            return true
        }
        return normalizedText.contains("cinematic")
            && (normalizedText.contains("color") || normalizedText.contains("colour")
                || normalizedText.contains("grade") || normalizedText.contains("look")
                || normalizedText.contains("video") || normalizedText.contains("clip"))
    }
}
