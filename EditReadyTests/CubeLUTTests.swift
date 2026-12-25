import CoreImage
import Foundation
import Testing
@testable import EditReady

@Suite("Cube LUT")
struct CubeLUTTests {
    private func swapLUTText() -> String {
        var lines = ["# test", "TITLE \"swap\"", "LUT_3D_SIZE 2"]
        for red in 0...1 {
            for green in 0...1 {
                for blue in 0...1 {
                    lines.append("\(blue) \(green) \(red)")
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    private func swapLUT() throws -> CubeLUT {
        try CubeLUT.parse(swapLUTText())
    }

    @Test func parsesSizeTitleAndEntries() throws {
        let lut = try swapLUT()
        #expect(lut.size == 2)
        #expect(lut.title == "swap")
        #expect(lut.values.count == 24)
    }

    @Test func missingSizeThrows() {
        #expect(throws: CubeLUTParseError.missingSize) {
            _ = try CubeLUT.parse("0 0 0\n")
        }
    }

    @Test func invalidSizeThrows() {
        #expect(throws: CubeLUTParseError.invalidSize(1)) {
            _ = try CubeLUT.parse("LUT_3D_SIZE 1\n0 0 0\n")
        }
    }

    @Test func oneDimensionalLUTIsRejected() {
        #expect(throws: CubeLUTParseError.unsupported1DSize) {
            _ = try CubeLUT.parse("LUT_1D_SIZE 2\n0 0 0\n")
        }
    }

    @Test func wrongEntryCountThrows() {
        #expect(throws: CubeLUTParseError.wrongEntryCount(expected: 8, actual: 1)) {
            _ = try CubeLUT.parse("LUT_3D_SIZE 2\n0 0 0\n")
        }
    }

    @Test func samplerSwapsChannelsTrilinearly() throws {
        let sampled = try swapLUT().sample(red: 0.2, green: 0.4, blue: 0.6)
        #expect(abs(sampled.red - 0.6) < 0.000_001)
        #expect(abs(sampled.green - 0.4) < 0.000_001)
        #expect(abs(sampled.blue - 0.2) < 0.000_001)
    }

    @Test func colorCubeFloatsUseRedFastestOrder() throws {
        let floats = try swapLUT().colorCubeFloats()
        #expect(Array(floats.prefix(8)) == [0, 0, 0, 1, 0, 0, 1, 1])
    }

    @Test func rendererAppliesSwapLUTToRedPixel() throws {
        let lut = try swapLUT()
        let image = CIImage(color: CIColor(red: 1, green: 0, blue: 0))
            .cropped(to: CGRect(x: 0, y: 0, width: 1, height: 1))
        let corrected = ColorCorrectionRenderer.apply(.neutral, lut: lut, to: image)
        let context = CIContext()
        let cgImage = try #require(context.createCGImage(
            corrected,
            from: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        ))
        let provider = try #require(cgImage.dataProvider)
        let bytes = try #require(provider.data as Data?)
        #expect(bytes[0] < 40)
        #expect(bytes[2] > 200)
    }
}

@Suite("Editor LUT actions")
@MainActor
struct EditorLUTActionTests {
    @Test func importAppliesLUTToSelectedClipAndClearRemovesIt() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        let clipID = viewModel.timeline.clips[0].id
        viewModel.selectClip(id: clipID)

        var lines = ["LUT_3D_SIZE 2"]
        for red in 0...1 {
            for green in 0...1 {
                for blue in 0...1 {
                    lines.append("\(blue) \(green) \(red)")
                }
            }
        }
        let lutURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("swap-\(UUID().uuidString).cube")
        try lines.joined(separator: "\n").write(to: lutURL, atomically: true, encoding: .utf8)

        await viewModel.importLUT(from: lutURL)
        #expect(viewModel.timeline.clips[0].lut?.size == 2)
        #expect(viewModel.selectedClipLUT?.size == 2)

        await viewModel.clearLUT(forClipID: clipID)
        #expect(viewModel.timeline.clips[0].lut == nil)
        viewModel.tearDown()
    }
}
