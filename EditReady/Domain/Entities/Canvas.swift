import Foundation

nonisolated struct CanvasSize: Equatable, Codable, Sendable {
    var width: Int
    var height: Int

    init(width: Int, height: Int) {
        self.width = max(2, width)
        self.height = max(2, height)
    }

    var aspectRatio: Double {
        Double(width) / Double(height)
    }

    static let defaultCanvas = CanvasPreset.landscape16x9.canvasSize
}

nonisolated enum CanvasPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case landscape16x9
    case portrait9x16
    case square1x1
    case classic3x2
    case cinema239

    var id: String { rawValue }

    var title: String {
        switch self {
        case .landscape16x9: return "16:9 Landscape"
        case .portrait9x16: return "9:16 Vertical"
        case .square1x1: return "1:1 Square"
        case .classic3x2: return "3:2 Classic"
        case .cinema239: return "2.39:1 Cinema"
        }
    }

    var canvasSize: CanvasSize {
        switch self {
        case .landscape16x9: return CanvasSize(width: 1920, height: 1080)
        case .portrait9x16: return CanvasSize(width: 1080, height: 1920)
        case .square1x1: return CanvasSize(width: 1080, height: 1080)
        case .classic3x2: return CanvasSize(width: 1620, height: 1080)
        case .cinema239: return CanvasSize(width: 1920, height: 804)
        }
    }

    static func matching(_ size: CanvasSize) -> CanvasPreset? {
        allCases.first { $0.canvasSize == size }
    }
}
