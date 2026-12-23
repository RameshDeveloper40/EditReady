import Foundation
import Testing
@testable import EditReady

@Suite("FCPXML resource edge cases")
struct FCPXMLResourceEdgeCaseTests {
    private func document(spine: String, resources: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <fcpxml version="1.9">
          <resources>
            <format id="r1" frameDuration="1/30s"/>
            \(resources)
          </resources>
          <library><event><project><sequence>
            <spine>
              \(spine)
            </spine>
          </sequence></project></event></library>
        </fcpxml>
        """
    }

    @Test func parseTreatsAssetsWithoutMediaRepsAsMissingMedia() throws {
        let xml = document(
            spine: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r3" offset="1s" start="0s" duration="1s"/>
            """,
            resources: """
            <asset id="r2" start="0s" duration="5s" hasVideo="1"></asset>
            <asset id="r3" start="0s" duration="5s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/valid.mov"/>
            </asset>
            """
        )

        let result = try FCPXML.parse(xml)

        #expect(result.clips.count == 1)
        #expect(result.unsupportedElements.contains("clip with missing media"))
    }

    @Test func parseIgnoresMediaRepsWithUnparseableURLs() throws {
        let xml = document(
            spine: """
                <asset-clip ref="r2" offset="0s" start="0s" duration="1s"/>
                <asset-clip ref="r3" offset="1s" start="0s" duration="1s"/>
            """,
            resources: """
            <asset id="r2" start="0s" duration="5s" hasVideo="1">
              <media-rep kind="original-media" src="ht tp://bad url"/>
            </asset>
            <asset id="r3" start="0s" duration="5s" hasVideo="1">
              <media-rep kind="original-media" src="file:///tmp/valid.mov"/>
            </asset>
            """
        )

        let result = try FCPXML.parse(xml)

        #expect(result.clips.count == 1)
        #expect(result.unsupportedElements.contains("clip with missing media"))
    }

    @Test func makeDocumentSkipsAssetsMissingFromTheAssetList() throws {
        let known = MediaAsset(name: "Known", duration: 10, kind: .video)
        let timeline = Timeline(
            clips: [
                TimelineClip(assetID: known.id, sourceRange: TimeRange(start: 0, duration: 2)),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 3))
            ],
            audioTracks: [[
                TimelineAudioClip(
                    assetID: UUID(),
                    sourceRange: TimeRange(start: 0, duration: 1),
                    timelineStart: 0
                )
            ]]
        )

        let document = FCPXML.makeDocument(
            projectName: "Partial",
            timeline: timeline,
            assets: [known],
            mediaURLs: [known.id: URL(fileURLWithPath: "/tmp/known.mov")],
            frameRate: 30
        )

        let result = try FCPXML.parse(document)
        #expect(result.clips.count == 1)
        #expect(result.audioClips.isEmpty)
    }

    @Test func makeDocumentEscapesSpecialCharacters() {
        let asset = MediaAsset(name: "A & B <c> \"d\" 'e'", duration: 4, kind: .video)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 1))]
        )

        let document = FCPXML.makeDocument(
            projectName: "P & <Q> \"R\" 'S'",
            timeline: timeline,
            assets: [asset],
            mediaURLs: [asset.id: URL(fileURLWithPath: "/tmp/special.mov")],
            frameRate: 30
        )

        #expect(document.contains("A &amp; B &lt;c&gt; &quot;d&quot; &apos;e&apos;"))
        #expect(document.contains("P &amp; &lt;Q&gt; &quot;R&quot; &apos;S&apos;"))
    }

    @Test func secondsRejectsMalformedFractions() {
        #expect(FCPXML.seconds(from: "1/2/3s") == nil)
        #expect(FCPXML.seconds(from: "abc/3s") == nil)
        #expect(FCPXML.seconds(from: "1.5") == 1.5)
    }
}
