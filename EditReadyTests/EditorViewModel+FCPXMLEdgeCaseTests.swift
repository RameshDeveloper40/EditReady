import Foundation
import Testing
@testable import EditReady

private struct FCPXMLImportFailure: LocalizedError {
    var errorDescription: String? { "Import failed" }
}

private struct FCPXMLExportFailure: LocalizedError {
    var errorDescription: String? { "Export failed" }
}

@Suite("FCPXML editor edge cases")
@MainActor
struct FCPXMLEditorEdgeCaseTests {
    private func writeXML(_ xml: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try xml.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func document(clips: String, assets: String, format: String = "1/30s") -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="\(format)"/>
            \(assets)
          </resources>
          <library><event><project><sequence>
            <spine>
              \(clips)
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
    }

    @Test func exportingAnEmptyTimelinePresentsANotice() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.exportFCPXML(to: URL(fileURLWithPath: "/tmp/edit.fcpxml"))

        #expect(viewModel.noticeMessage == "Add clips to the timeline before exporting.")
        #expect(harness.documentExportService.writtenTexts.isEmpty)
        viewModel.tearDown()
    }

    @Test func exportingWithTitlesWarnsTheyAreNotIncluded() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        _ =         _ = await viewModel.addTitle(text: "Headline")

        await viewModel.exportFCPXML(to: URL(fileURLWithPath: "/tmp/edit.fcpxml"))

        #expect(harness.documentExportService.writtenTexts.first?.contains("<fcpxml") == true)
        #expect(viewModel.noticeMessage?.contains("Titles are not included") == true)
        viewModel.tearDown()
    }

    @Test func importingWhenMediaCannotBeImportedPresentsANotice() async throws {
        let harness = TestHarness()
        harness.mediaLibrary.importError = FCPXMLImportFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: #"<asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>"#,
                assets: """
                <asset id="r2" start="0s" duration="5s" hasVideo="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.noticeMessage == "No clips could be imported from the FCPXML file.")
        #expect(viewModel.errorMessage == "Import failed")
        #expect(viewModel.timeline.isEmpty)
        viewModel.tearDown()
    }

    @Test func confirmingWithoutAPendingURLDoesNothing() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.confirmFCPXMLImport()

        #expect(viewModel.timeline.isEmpty)
        #expect(!viewModel.isConfirmingFCPXMLImport)
        viewModel.tearDown()
    }

    @Test func importingSkipsClipsPastTheAssetDuration() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r2" offset="1s" start="9s" duration="1s"/>
                """,
                assets: """
                <asset id="r2" start="0s" duration="10s" hasVideo="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.noticeMessage?.contains("1 clip(s) with missing media") == true)
        viewModel.tearDown()
    }

    @Test func importingAudioOnALowerLaneCreatesExtraTracks() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r2" lane="-2" offset="0s" start="0s" duration="1s"/>
                """,
                assets: """
                <asset id="r2" start="0s" duration="5s" hasVideo="1" hasAudio="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.audioTracks.count == 2)
        #expect(viewModel.timeline.audioTracks[1].count == 1)
        viewModel.tearDown()
    }

    @Test func exportingWhenTheWriteFailsPresentsTheError() async {
        let harness = TestHarness()
        harness.documentExportService.error = FCPXMLExportFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))

        await viewModel.exportFCPXML(to: URL(fileURLWithPath: "/tmp/edit.fcpxml"))

        #expect(viewModel.errorMessage == "Export failed")
        #expect(harness.documentExportService.writtenTexts.isEmpty)
        viewModel.tearDown()
    }

    @Test func confirmingAPendingImportImportsTheFile() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: #"<asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>"#,
                assets: """
                <asset id="r2" start="0s" duration="5s" hasVideo="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }
        viewModel.beginFCPXMLImport(from: xmlURL)
        #expect(viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == xmlURL)

        await viewModel.confirmFCPXMLImport()

        #expect(!viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == nil)
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func importingAClipAfterAGapWarnsAboutTheGap() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r2" offset="2s" start="1s" duration="1s"/>
                """,
                assets: """
                <asset id="r2" start="0s" duration="5s" hasVideo="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 2)
        #expect(viewModel.noticeMessage?.contains("gaps in the video spine") == true)
        viewModel.tearDown()
    }

    @Test func importingAudioPastTheAssetDurationSkipsIt() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r2" lane="-1" offset="0s" start="9s" duration="1s"/>
                """,
                assets: """
                <asset id="r2" start="0s" duration="10s" hasVideo="1" hasAudio="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.allAudioClips.isEmpty)
        #expect(viewModel.noticeMessage?.contains("1 clip(s) with missing media") == true)
        viewModel.tearDown()
    }

    @Test func importingAudioWhoseMediaCannotBeImportedSkipsIt() async throws {
        let harness = TestHarness()
        let library = SelectiveMediaLibrary(base: harness.mediaLibrary)
        library.failingImportPath = "/tmp/music.mov"
        let viewModel = makeInjectedEditorViewModel(harness, mediaLibrary: library)
        await viewModel.load()
        let xmlURL = try writeXML(
            document(
                clips: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r3" lane="-1" offset="0s" start="0s" duration="1s"/>
                """,
                assets: """
                <asset id="r2" start="0s" duration="5s" hasVideo="1">
                  <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
                </asset>
                <asset id="r3" start="0s" duration="5s" hasAudio="1">
                  <media-rep kind="original-media" src="file:///tmp/music.mov"/>
                </asset>
                """
            )
        )
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.allAudioClips.isEmpty)
        #expect(viewModel.errorMessage == "Import failed")
        #expect(viewModel.noticeMessage?.contains("1 clip(s) with missing media") == true)
        viewModel.tearDown()
    }
}
