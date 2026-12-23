import Foundation
import Testing
@testable import EditReady

@Suite("FCPXML edge cases")
struct FCPXMLEdgeCaseTests {
    private func document(spine: String, resources: String? = nil) -> String {
        let resourceXML = resources ?? """
        <asset id="r2" start="0s" duration="5s" hasVideo="1">
          <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
        </asset>
        """
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            \(resourceXML)
          </resources>
          <library><event><project><sequence>
            <spine>
              \(spine)
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
    }

    @Test func timeStringClampsNegativeSecondsAndInvalidRates() {
        #expect(FCPXML.timeString(seconds: -1, frameRate: 30) == "0/30000s")
        #expect(FCPXML.timeString(seconds: 1, frameRate: 0) == FCPXML.timeString(seconds: 1, frameRate: 30))
    }

    @Test func secondsTrimsWhitespace() {
        #expect(FCPXML.seconds(from: "  12s  ") == 12)
    }

    @Test func parseReportsMissingMediaZeroLengthAndMissingStart() throws {
        let xml = document(spine: """
            <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
            <asset-clip ref="r9" offset="0s" start="0s" duration="1s"/>
            <asset-clip ref="r2" offset="0s" start="5s" duration="1s"/>
            <asset-clip ref="r2" offset="0s" duration="1s"/>
        """)

        let result = try FCPXML.parse(xml)

        #expect(result.clips.count == 1)
        #expect(result.unsupportedElements.contains("clip with missing media"))
        #expect(result.unsupportedElements.contains("zero-length clip"))
        #expect(result.unsupportedElements.contains("clip without source range"))
    }

    @Test func parseClampsSourceStartToTheAssetStart() throws {
        let xml = document(
            spine: #"<asset-clip ref="r2" offset="0s" start="1s" duration="2s"/>"#,
            resources: """
            <asset id="r2" start="2s" duration="10s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
            </asset>
            """
        )

        let result = try FCPXML.parse(xml)

        #expect(result.clips.first?.sourceStart == 0)
        #expect(result.clips.first?.duration == 2)
    }

    @Test func parseUsesAvailableDurationWhenClipDurationIsMissing() throws {
        let xml = document(
            spine: #"<asset-clip ref="r2" offset="0s" start="1s"/>"#,
            resources: """
            <asset id="r2" start="0s" duration="4s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
            </asset>
            """
        )

        let result = try FCPXML.parse(xml)

        #expect(result.clips.first?.duration == 3)
    }

    @Test func parseIgnoresNestedSpinesAndTreatsBadLanesAsVideo() throws {
        let xml = document(spine: """
            <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
            <asset-clip ref="r2" lane="front" offset="1s" start="0s" duration="1s"/>
            <spine>
              <asset-clip ref="r2" offset="2s" start="0s" duration="1s"/>
            </spine>
        """)

        let result = try FCPXML.parse(xml)

        #expect(result.clips.count == 2)
        #expect(result.audioClips.isEmpty)
    }

    @Test func parseReadsFrameRateFromTheFormatElement() throws {
        let xml = document(spine: #"<asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>"#)
            .replacingOccurrences(of: #"frameDuration="1/30s""#, with: #"frameDuration="1/25s""#)

        let result = try FCPXML.parse(xml)

        #expect(result.frameRate == 25)
    }

    @Test func parseIgnoresAZeroFrameDuration() throws {
        let xml = document(spine: #"<asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>"#)
            .replacingOccurrences(of: #"frameDuration="1/30s""#, with: #"frameDuration="0s""#)

        let result = try FCPXML.parse(xml)

        #expect(result.frameRate == nil)
    }

    @Test func parseClampsAudioClipDurationToAvailableMedia() throws {
        let xml = document(
            spine: #"<asset-clip ref="r2" lane="-1" offset="4s" start="1s" duration="5s"/>"#,
            resources: """
            <asset id="r2" start="0s" duration="2s" hasVideo="1" hasAudio="1">
              <media-rep kind="original-media" src="file:///tmp/clip.mov"/>
            </asset>
            """
        )

        let result = try FCPXML.parse(xml)

        let audio = try #require(result.audioClips.first)
        #expect(audio.sourceStart == 1)
        #expect(audio.duration == 1)
        #expect(audio.timelineStart == 4)
        #expect(audio.lane == -1)
    }

    @Test func makeDocumentSkipsClipsWithoutMediaURLs() {
        let asset = MediaAsset(name: "Missing", duration: 4, kind: .video)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 2))]
        )

        let document = FCPXML.makeDocument(
            projectName: "No URL",
            timeline: timeline,
            assets: [asset],
            mediaURLs: [:],
            frameRate: 30
        )

        #expect(!document.contains("<asset-clip"))
        #expect(document.contains("<format id=\"r1\""))
        #expect(!document.contains("<asset id=\"r2\""))
    }

    @Test func makeDocumentMarksAudioOnlyAssets() {
        let asset = MediaAsset(name: "Music", duration: 4, kind: .audio)
        let timeline = Timeline(
            audioTracks: [[
                TimelineAudioClip(
                    assetID: asset.id,
                    sourceRange: TimeRange(start: 0, duration: 2),
                    timelineStart: 0
                )
            ]]
        )

        let document = FCPXML.makeDocument(
            projectName: "Audio",
            timeline: timeline,
            assets: [asset],
            mediaURLs: [asset.id: URL(fileURLWithPath: "/tmp/music.m4a")],
            frameRate: 30
        )

        #expect(document.contains("hasVideo=\"0\""))
    }
}
