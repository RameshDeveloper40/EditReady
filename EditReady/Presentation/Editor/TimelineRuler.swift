import SwiftUI

struct TimelineRuler: View {
    let duration: Double
    let pixelsPerSecond: Double
    var markers: [TimelineMarker] = []

    var body: some View {
        Canvas { context, size in
            let step = tickStep
            var tick = 0.0
            while tick <= duration {
                let x = tick * pixelsPerSecond
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height - 6))
                path.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(path, with: .color(ColorPalette.border), lineWidth: 1)
                let label = Text(tick.shortClockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                context.draw(label, at: CGPoint(x: x + 3, y: 4), anchor: .leading)
                tick += step
            }
            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: size.height - 0.5))
            baseline.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
            context.stroke(baseline, with: .color(ColorPalette.border), lineWidth: 1)
            for marker in markers {
                let x = marker.time * pixelsPerSecond
                guard x >= 0, x <= size.width else { continue }
                var diamond = Path()
                diamond.move(to: CGPoint(x: x, y: 1))
                diamond.addLine(to: CGPoint(x: x + 5, y: 6))
                diamond.addLine(to: CGPoint(x: x, y: 11))
                diamond.addLine(to: CGPoint(x: x - 5, y: 6))
                diamond.closeSubpath()
                context.fill(diamond, with: .color(ColorPalette.accent))
            }
        }
        .background(ColorPalette.panelBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Timeline ruler")
        .accessibilityValue("\(Int(duration)) seconds, \(markers.count) markers")
    }

    private var tickStep: Double {
        let candidates: [Double] = [1, 2, 5, 10, 15, 30, 60, 120]
        return candidates.first { $0 * pixelsPerSecond >= 50 } ?? 120
    }
}
