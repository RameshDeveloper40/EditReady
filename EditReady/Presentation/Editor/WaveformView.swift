import SwiftUI

struct WaveformView: View {
    let peaks: [Float]
    var color: Color = ColorPalette.accent.opacity(0.55)

    var body: some View {
        Canvas { context, size in
            guard !peaks.isEmpty, size.width > 0, size.height > 0 else { return }
            let slotWidth = size.width / CGFloat(peaks.count)
            let barWidth = max(0.5, slotWidth - 1)
            var path = Path()
            for (index, peak) in peaks.enumerated() {
                let clampedPeak = CGFloat(min(max(peak, 0), 1))
                let barHeight = max(1, clampedPeak * size.height)
                let rect = CGRect(
                    x: CGFloat(index) * slotWidth,
                    y: (size.height - barHeight) / 2,
                    width: barWidth,
                    height: barHeight
                )
                path.addPath(Path(rect))
            }
            context.fill(path, with: .color(color))
        }
        .accessibilityHidden(true)
    }
}
