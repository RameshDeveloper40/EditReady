import SwiftUI
import Testing
@testable import EditReady

@Suite("Flow layout")
@MainActor
struct FlowLayoutTests {
    private let labels = ["alpha", "beta gamma", "delta epsilon zeta", "eta theta iota"]

    private func flowLayout(spacing: CGFloat = 4, labels: [String]? = nil) -> some View {
        FlowLayout(spacing: spacing) {
            ForEach(labels ?? self.labels, id: \.self) { label in
                Text(label).font(Typography.caption())
            }
        }
    }

    @Test(arguments: [60.0, 120.0, 240.0, 600.0])
    func rendersAtEachWidth(width: Double) {
        ViewHost.render(flowLayout(), size: CGSize(width: width, height: 200))
    }

    @Test(arguments: [0.0, 4.0, 16.0])
    func rendersAtEachSpacing(spacing: Double) {
        ViewHost.render(
            flowLayout(spacing: CGFloat(spacing)),
            size: CGSize(width: 160, height: 200)
        )
    }

    @Test func rendersWithoutChildren() {
        ViewHost.render(FlowLayout { }, size: CGSize(width: 120, height: 60))
    }

    @Test func rendersSingleChild() {
        ViewHost.render(flowLayout(labels: ["only"]), size: CGSize(width: 200, height: 60))
    }

    @Test func narrowWidthWrapsIntoMoreRows() throws {
        let wideHeight = try #require(measuredHeight(width: 600))
        let narrowHeight = try #require(measuredHeight(width: 80))

        #expect(narrowHeight > wideHeight)
    }

    private func measuredHeight(width: CGFloat) -> CGFloat? {
        let renderer = ImageRenderer(content: flowLayout().frame(width: width))
        renderer.scale = 1
        return renderer.nsImage?.size.height
    }
}
