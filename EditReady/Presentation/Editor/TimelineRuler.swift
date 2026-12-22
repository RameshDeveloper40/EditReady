import SwiftUI

struct TimelineRuler: View {
    let duration: Double
    let pixelsPerSecond: Double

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
        }
        .background(ColorPalette.panelBackground)
        .accessibilityHidden(true)
    }

    private var tickStep: Double {
        let candidates: [Double] = [1, 2, 5, 10, 15, 30, 60, 120]
        return candidates.first { $0 * pixelsPerSecond >= 50 } ?? 120
    }
}
