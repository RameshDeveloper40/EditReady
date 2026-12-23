import Foundation
import Testing
@testable import EditReady

@Suite("FCPXML interchange")
struct FCPXMLTests {
    private let frameRate = 30.0

    @Test func timeStringsRoundTrip() throws {
        for seconds in [0.0, 0.5, 1.0, 2.4, 10.0] {
            let formatted = FCPXML.timeString(seconds: seconds, frameRate: frameRate)
            let parsed = try #require(FCPXML.seconds(from: formatted))
            #expect(abs(parsed - seconds) < 0.001)
        }
    }

    @Test func parsesRationalAndPlainTimes() {
        #expect(FCPXML.seconds(from: "1001/30000s") == 1001.0 / 30000.0)
        #expect(FCPXML.seconds(from: "12s") == 12)
        #expect(FCPXML.seconds(from: "1/0s") == nil)
        #expect(FCPXML.seconds(from: "nonsense") == nil)
    }

    @Test func roundTripPreservesClipCountOrderAndDuration() throws {
        let firstAsset = MediaAsset(name: "First & best", duration: 10, kind: .video, frameRate: frameRate)
        let secondAsset = MediaAsset(name: "Second", duration: 8, kind: .video, frameRate: frameRate)
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: firstAsset.id, sourceRange: TimeRange(start: 1, duration: 2)),
                TimelineClip(assetID: secondAsset.id, sourceRange: TimeRange(start: 0.5, duration: 3)),
                TimelineClip(assetID: firstAsset.id, sourceRange: TimeRange(start: 4, duration: 1))
            ]
        )
        let document = FCPXML.makeDocument(
            projectName: "Round Trip",
            timeline: timeline,
            assets: [firstAsset, secondAsset],
            mediaURLs: [
                firstAsset.id: URL(fileURLWithPath: "/tmp/first.mov"),
                secondAsset.id: URL(fileURLWithPath: "/tmp/second.mov")
            ],
            frameRate: frameRate
        )

        let result = try FCPXML.parse(document)

        #expect(result.clips.count == timeline.clips.count)
        let importedDuration = result.clips.reduce(0) { $0 + $1.duration }
        #expect(abs(importedDuration - timeline.videoDuration) < 0.1)
        #expect(abs(result.clips[0].sourceStart - 1) < 0.05)
        #expect(abs(result.clips[1].sourceStart - 0.5) < 0.05)
        #expect(result.clips[0].mediaURL.lastPathComponent == "first.mov")
        #expect(result.clips[1].mediaURL.lastPathComponent == "second.mov")
        #expect(result.frameRate != nil)
    }

    @Test func exportIncludesAudioLanes() throws {
        let audioAsset = MediaAsset(name: "Music", duration: 6, kind: .audio)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2))],
            audioTracks: [
                [
                    TimelineAudioClip(
                        assetID: audioAsset.id,
                        sourceRange: TimeRange(start: 0, duration: 4),
                        timelineStart: 1
                    )
                ]
            ]
        )
        let document = FCPXML.makeDocument(
            projectName: "Audio",
            timeline: timeline,
            assets: [audioAsset],
            mediaURLs: [audioAsset.id: URL(fileURLWithPath: "/tmp/music.m4a")],
            frameRate: frameRate
        )

        #expect(document.contains("lane=\"-1\""))
        #expect(document.contains("audioRole=\"dialogue\""))
    }

    @Test func parseReportsUnsupportedElements() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <asset id="r2" start="0s" duration="8s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
            </asset>
          </resources>
          <library>
            <event name="E">
              <project name="P">
                <sequence duration="10s">
                  <spine>
                    <asset-clip ref="r2" offset="0s" start="0s" duration="2s"/>
                    <transition offset="2s" duration="1s"/>
                    <title offset="3s" duration="2s"/>
                    <gap offset="5s" duration="1s"/>
                    <asset-clip ref="r2" lane="1" offset="0s" start="0s" duration="1s"/>
                  </spine>
                </sequence>
              </project>
            </event>
          </library>
        </fcpxml>
        """

        let result = try FCPXML.parse(xml)

        #expect(result.clips.count == 1)
        #expect(result.audioClips.count == 1)
        #expect(result.audioClips.first?.lane == 1)
        #expect(result.unsupportedElements.contains("transition"))
        #expect(result.unsupportedElements.contains("title"))
        #expect(result.unsupportedElements.contains("gap"))
        #expect(!result.unsupportedElements.contains("connected clip"))
    }

    @Test func exportThenParseRoundTripsAudioAndOffsets() throws {
        let videoAsset = MediaAsset(name: "Shot", duration: 20, kind: .video)
        let audioAsset = MediaAsset(name: "Music", duration: 20, kind: .audio)
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: videoAsset.id, sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: videoAsset.id, sourceRange: TimeRange(start: 5, duration: 3))
            ],
            audioTracks: [
                [
                    TimelineAudioClip(
                        assetID: audioAsset.id,
                        sourceRange: TimeRange(start: 1, duration: 2),
                        timelineStart: 4
                    )
                ]
            ]
        )
        let document = FCPXML.makeDocument(
            projectName: "Round Trip",
            timeline: timeline,
            assets: [videoAsset, audioAsset],
            mediaURLs: [
                videoAsset.id: URL(fileURLWithPath: "/tmp/shot.mov"),
                audioAsset.id: URL(fileURLWithPath: "/tmp/music.m4a")
            ],
            frameRate: frameRate
        )

        let result = try FCPXML.parse(document)

        #expect(result.clips.count == 2)
        #expect(abs(result.clips[1].timelineStart - 2) < 0.05)
        #expect(result.audioClips.count == 1)
        let audio = try #require(result.audioClips.first)
        #expect(audio.lane == -1)
        #expect(abs(audio.timelineStart - 4) < 0.05)
        #expect(abs(audio.sourceStart - 1) < 0.05)
    }

    @Test func parseThrowsForGarbage() {
        #expect(throws: FCPXMLError.unreadableDocument) {
            try FCPXML.parse("this is not xml")
        }
    }

    @Test func errorsDescribeThemselves() {
        #expect(FCPXMLError.unreadableDocument.errorDescription == "The FCPXML file could not be read.")
        #expect(FCPXMLError.noClips.errorDescription == "The FCPXML file contains no importable clips.")
    }

    @Test func parseThrowsWhenNoClipsExist() {
        let xml = """
        <fcpxml version="1.9"><library><event><project><sequence><spine></spine></sequence></project></event></library></fcpxml>
        """
        #expect(throws: FCPXMLError.noClips) {
            try FCPXML.parse(xml)
        }
    }
}

@Suite("FCPXML editor flow")
@MainActor
struct FCPXMLEditorFlowTests {
    private func makeProject(harness: TestHarness, viewModel: EditorViewModel) {
        harness.mediaLibrary.assets = [
            MediaAsset(name: "Source", duration: 10, kind: .video)
        ]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: harness.mediaLibrary.assets[0].id, sourceRange: TimeRange(start: 0, duration: 1))]
        )
    }

    @Test func exportWritesFCPXMLDocument() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        makeProject(harness: harness, viewModel: viewModel)
        await viewModel.load()
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")

        await viewModel.exportFCPXML(to: outputURL)

        let written = try #require(harness.documentExportService.writtenTexts.first)
        #expect(written.contains("<fcpxml version=\"1.9\">"))
        #expect(written.contains("<asset-clip"))
        #expect(harness.documentExportService.writtenURLs == [outputURL])
        viewModel.tearDown()
    }

    @Test func importReplacesTimelineAndUndoRestoresIt() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        makeProject(harness: harness, viewModel: viewModel)
        await viewModel.load()
        let originalTimeline = viewModel.timeline

        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="5s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/imported.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" offset="0s" start="1s" duration="2s"/>
              <asset-clip ref="r2" offset="2s" start="3s" duration="1s"/>
              <gap offset="3s" duration="1s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
        let xmlURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try xml.write(to: xmlURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.assets.count == 2)
        #expect(viewModel.timeline.clips.count == 2)
        #expect(viewModel.timeline.clips[0].sourceRange == TimeRange(start: 1, duration: 2))
        #expect(viewModel.timeline.clips[1].sourceRange == TimeRange(start: 3, duration: 1))
        #expect(viewModel.noticeMessage?.contains("gap") == true)

        await viewModel.undo()
        #expect(viewModel.timeline == originalTimeline)
        viewModel.tearDown()
    }

    @Test func importRestoresAudioLaneClips() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="10s" hasVideo="1" hasAudio="1">
              <media-rep kind="original-media" src="file:///tmp/source.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" offset="0s" start="0s" duration="2s"/>
              <asset-clip ref="r2" lane="-1" offset="1s" start="3s" duration="2s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
        let xmlURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try xml.write(to: xmlURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        #expect(viewModel.timeline.audioTracks[0][0].timelineStart == 1)
        #expect(viewModel.timeline.audioTracks[0][0].sourceRange == TimeRange(start: 3, duration: 2))
        viewModel.tearDown()
    }

    @Test func importWaitsForConfirmation() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let originalTimeline = viewModel.timeline
        let xmlURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try "<fcpxml version=\"1.9\"></fcpxml>".write(to: xmlURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        viewModel.beginFCPXMLImport(from: xmlURL)

        #expect(viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == xmlURL)
        #expect(viewModel.timeline == originalTimeline)

        viewModel.cancelFCPXMLImport()
        #expect(!viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == nil)
        #expect(viewModel.timeline == originalTimeline)
        viewModel.tearDown()
    }

    @Test func importReportsUnreadableFile() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        let missingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")

        await viewModel.importFCPXML(from: missingURL)

        #expect(viewModel.errorMessage != nil)
        viewModel.tearDown()
    }

    @Test func exportFailureIsReported() async {
        struct ExportTestError: LocalizedError {
            var errorDescription: String? { "FCPXML export failed" }
        }
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        makeProject(harness: harness, viewModel: viewModel)
        await viewModel.load()
        harness.documentExportService.error = ExportTestError()

        await viewModel.exportFCPXML(
            to: FileManager.default.temporaryDirectory.appendingPathComponent("out.fcpxml")
        )

        #expect(viewModel.errorMessage == "FCPXML export failed")
        viewModel.tearDown()
    }

    @Test func confirmedImportAppliesThePendingFile() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xmlURL = try writeImportableXML()
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        viewModel.beginFCPXMLImport(from: xmlURL)
        await viewModel.confirmFCPXMLImport()

        #expect(!viewModel.isConfirmingFCPXMLImport)
        #expect(viewModel.pendingFCPXMLImportURL == nil)
        #expect(viewModel.timeline.clips.count == 1)
        viewModel.tearDown()
    }

    @Test func importDropsTimelineGapsAndReportsThem() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="10s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/source.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" offset="0s" start="0s" duration="2s"/>
              <asset-clip ref="r2" offset="3s" start="0s" duration="1s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
        let xmlURL = try write(xml)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.clips.count == 2)
        #expect(viewModel.noticeMessage?.contains("gaps in the video spine") == true)
        viewModel.tearDown()
    }

    @Test func importSkipsAudioWhenMediaCannotBeImported() async throws {
        struct ImportTestError: Error {}
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        harness.mediaLibrary.importError = ImportTestError()
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="10s" hasVideo="1" hasAudio="1">
              <media-rep kind="original-media" src="file:///tmp/source.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" lane="-1" offset="0s" start="0s" duration="2s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
        let xmlURL = try write(xml)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.noticeMessage == "No clips could be imported from the FCPXML file.")
        viewModel.tearDown()
    }

    @Test func importSkipsAudioPastTheEndOfItsAsset() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="10s" hasVideo="1" hasAudio="1">
              <media-rep kind="original-media" src="file:///tmp/source.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" lane="-1" offset="0s" start="6s" duration="1s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
        let xmlURL = try write(xml)
        defer { try? FileManager.default.removeItem(at: xmlURL) }

        await viewModel.importFCPXML(from: xmlURL)

        #expect(viewModel.timeline.isEmpty)
        #expect(viewModel.noticeMessage == "No clips could be imported from the FCPXML file.")
        viewModel.tearDown()
    }

    private func write(_ xml: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("fcpxml")
        try xml.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func writeImportableXML() throws -> URL {
        try write("""
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            <asset id="r2" start="0s" duration="5s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/imported.mov"/>
            </asset>
          </resources>
          <library><event><project><sequence>
            <spine>
              <asset-clip ref="r2" offset="0s" start="0s" duration="2s"/>
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """)
    }
}
