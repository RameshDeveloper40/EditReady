import SwiftUI
import Testing
@testable import EditReady

@Suite("Motion graphics preview view")
@MainActor
struct MotionGraphicsPreviewViewTests {
    @Test(arguments: MotionGraphicsStyle.allCases)
    func rendersDefaultTemplate(style: MotionGraphicsStyle) {
        let template = MotionGraphicsTemplate(style: style, timelineStart: 0)

        ViewHost.render(MotionGraphicsPreviewView(template: template))
    }

    @Test(arguments: MotionGraphicsStyle.allCases)
    func rendersCustomTemplateAtVideoSize(style: MotionGraphicsStyle) {
        let template = MotionGraphicsTemplate(
            style: style,
            headline: "Custom headline",
            subheadline: "Custom subheadline",
            accentColor: RGBAColor(red: 1, green: 0, blue: 0),
            textColor: RGBAColor(red: 0, green: 0, blue: 1),
            timelineStart: 1.5,
            duration: 4
        )

        ViewHost.render(
            MotionGraphicsPreviewView(template: template),
            size: CGSize(width: 640, height: 360)
        )
    }

    @Test func rendersEmptyText() {
        let template = MotionGraphicsTemplate(
            style: .lowerThird,
            headline: "",
            subheadline: "",
            timelineStart: 0
        )

        ViewHost.render(MotionGraphicsPreviewView(template: template))
    }
}
