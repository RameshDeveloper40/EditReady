import Foundation
import Testing
@testable import EditReady

@Suite("Caption style mappings")
struct CaptionStyleMappingTests {
    @Test func presetTitlesAndMultipliersCoverEveryCase() {
        #expect(CaptionStylePreset.classic.title == "Classic")
        #expect(CaptionStylePreset.bold.title == "Bold")
        #expect(CaptionStylePreset.boxed.title == "Boxed")
        #expect(CaptionStylePreset.outline.title == "Outline")
        #expect(CaptionStylePreset.wordPop.title == "Word Pop")

        #expect(CaptionStylePreset.classic.fontScaleMultiplier == 1.0)
        #expect(CaptionStylePreset.bold.fontScaleMultiplier == 1.1)
        #expect(CaptionStylePreset.boxed.fontScaleMultiplier == 1.0)
        #expect(CaptionStylePreset.outline.fontScaleMultiplier == 1.0)
        #expect(CaptionStylePreset.wordPop.fontScaleMultiplier == 1.15)
    }

    @Test func presetFontWeightsCoverEveryCase() {
        #expect(CaptionStylePreset.classic.fontWeight == .medium)
        #expect(CaptionStylePreset.bold.fontWeight == .bold)
        #expect(CaptionStylePreset.boxed.fontWeight == .heavy)
        #expect(CaptionStylePreset.outline.fontWeight == .heavy)
        #expect(CaptionStylePreset.wordPop.fontWeight == .bold)
    }

    @Test func presetBackgroundsMatchTheDesign() {
        #expect(CaptionStylePreset.classic.usesBackground)
        #expect(CaptionStylePreset.bold.usesBackground)
        #expect(CaptionStylePreset.boxed.usesBackground)
        #expect(!CaptionStylePreset.outline.usesBackground)
        #expect(CaptionStylePreset.wordPop.usesBackground)
    }

    @Test func positionTitlesAndAnchorsCoverEveryCase() {
        #expect(CaptionPosition.top.title == "Top")
        #expect(CaptionPosition.center.title == "Center")
        #expect(CaptionPosition.bottom.title == "Bottom")

        #expect(CaptionPosition.top.verticalAnchor == 0.88)
        #expect(CaptionPosition.center.verticalAnchor == 0.5)
        #expect(CaptionPosition.bottom.verticalAnchor == 0.08)
        for position in CaptionPosition.allCases {
            #expect((0...1).contains(position.verticalAnchor))
            #expect(position.id == position.rawValue)
        }
    }

    @Test func fontWeightsRoundTripThroughTheirRawValues() {
        for weight in CaptionFontWeight.allCases {
            #expect(CaptionFontWeight(rawValue: weight.rawValue) == weight)
        }
    }

    @Test func resettingTheDefaultStyleRestoresTheFactoryDefault() {
        var settings = CaptionStyleSettings(defaultStyle: CaptionStyle(preset: .bold, fontScale: 1.6))

        settings.resetStyle(for: nil)

        #expect(settings.defaultStyle == .default)
        #expect(settings.style(for: nil) == .default)
    }
}
