import Foundation

nonisolated struct FCPXMLImportedClip: Equatable, Sendable {
    let mediaURL: URL
    let sourceStart: Double
    let duration: Double
    let timelineStart: Double
}

nonisolated struct FCPXMLImportedAudioClip: Equatable, Sendable {
    let mediaURL: URL
    let sourceStart: Double
    let duration: Double
    let timelineStart: Double
    let lane: Int
}

nonisolated struct FCPXMLImportResult: Equatable, Sendable {
    let clips: [FCPXMLImportedClip]
    let audioClips: [FCPXMLImportedAudioClip]
    let unsupportedElements: [String]
    let frameRate: Double?
}

nonisolated enum FCPXMLError: LocalizedError, Equatable {
    case unreadableDocument
    case noClips

    var errorDescription: String? {
        switch self {
        case .unreadableDocument:
            return "The FCPXML file could not be read."
        case .noClips:
            return "The FCPXML file contains no importable clips."
        }
    }
}

nonisolated enum FCPXML {
    static func timeString(seconds: Double, frameRate: Double) -> String {
        let safeRate = frameRate > 0 ? frameRate : 30
        let frames = max(0, Int((seconds * safeRate).rounded()))
        let denominator = max(1, Int((safeRate * 1000).rounded()))
        return "\(frames * 1000)/\(denominator)s"
    }

    static func seconds(from time: String) -> Double? {
        var value = time.trimmingCharacters(in: .whitespaces)
        if value.hasSuffix("s") {
            value.removeLast()
        }
        if value.contains("/") {
            let parts = value.split(separator: "/")
            guard parts.count == 2,
                  let numerator = Double(parts[0]),
                  let denominator = Double(parts[1]),
                  denominator != 0 else { return nil }
            return numerator / denominator
        }
        return Double(value)
    }

    static func makeDocument(
        projectName: String,
        timeline: Timeline,
        assets: [MediaAsset],
        mediaURLs: [UUID: URL],
        frameRate: Double
    ) -> String {
        let safeRate = frameRate > 0 ? frameRate : 30
        let frameDuration = timeString(seconds: 1 / safeRate, frameRate: safeRate)

        var usedAssetIDs: [UUID] = []
        for clip in timeline.clips where !usedAssetIDs.contains(clip.assetID) {
            usedAssetIDs.append(clip.assetID)
        }
        for track in timeline.audioTracks {
            for clip in track where !usedAssetIDs.contains(clip.assetID) {
                usedAssetIDs.append(clip.assetID)
            }
        }

        var resourceLines: [String] = ["    <format id=\"r1\" frameDuration=\"\(frameDuration)\"/>"]
        var resourceIDByAssetID: [UUID: String] = [:]
        var nextResourceIndex = 2
        for assetID in usedAssetIDs {
            guard let asset = assets.first(where: { $0.id == assetID }),
                  let mediaURL = mediaURLs[assetID] else { continue }
            let resourceID = "r\(nextResourceIndex)"
            nextResourceIndex += 1
            resourceIDByAssetID[assetID] = resourceID
            let hasVideo = asset.kind == .video ? 1 : 0
            resourceLines.append(
                "    <asset id=\"\(resourceID)\" name=\"\(escape(asset.name))\" start=\"0s\" duration=\"\(timeString(seconds: asset.duration, frameRate: safeRate))\" hasVideo=\"\(hasVideo)\" hasAudio=\"1\" format=\"r1\">"
            )
            resourceLines.append("      <media-rep kind=\"original-media\" src=\"\(escape(mediaURL.absoluteString))\"/>")
            resourceLines.append("    </asset>")
        }

        var spineLines: [String] = []
        var offset = 0.0
        for clip in timeline.clips {
            guard let resourceID = resourceIDByAssetID[clip.assetID] else { continue }
            spineLines.append(
                "        <asset-clip ref=\"\(resourceID)\" offset=\"\(timeString(seconds: offset, frameRate: safeRate))\" start=\"\(timeString(seconds: clip.sourceRange.start, frameRate: safeRate))\" duration=\"\(timeString(seconds: clip.duration, frameRate: safeRate))\"/>"
            )
            offset += clip.duration
        }
        for (trackIndex, track) in timeline.audioTracks.enumerated() {
            for clip in track {
                guard let resourceID = resourceIDByAssetID[clip.assetID] else { continue }
                spineLines.append(
                    "        <asset-clip ref=\"\(resourceID)\" lane=\"\(-(trackIndex + 1))\" offset=\"\(timeString(seconds: clip.timelineStart, frameRate: safeRate))\" start=\"\(timeString(seconds: clip.sourceRange.start, frameRate: safeRate))\" duration=\"\(timeString(seconds: clip.duration, frameRate: safeRate))\" audioRole=\"dialogue\"/>"
                )
            }
        }

        let duration = timeString(seconds: timeline.duration, frameRate: safeRate)
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE fcpxml>
        <fcpxml version="1.9">
          <resources>
        \(resourceLines.joined(separator: "\n"))
          </resources>
          <library>
            <event name="EditReady">
              <project name="\(escape(projectName))">
                <sequence format="r1" duration="\(duration)" tcStart="0s" tcFormat="NDF">
                  <spine>
        \(spineLines.joined(separator: "\n"))
                  </spine>
                </sequence>
              </project>
            </event>
          </library>
        </fcpxml>
        """
    }

    static func parse(_ xml: String) throws -> FCPXMLImportResult {
        guard let data = xml.data(using: .utf8) else {
            throw FCPXMLError.unreadableDocument
        }
        let delegate = FCPXMLImportDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else {
            throw FCPXMLError.unreadableDocument
        }

        var clips: [FCPXMLImportedClip] = []
        var audioClips: [FCPXMLImportedAudioClip] = []
        var unsupported = delegate.unsupportedElements
        for record in delegate.clipRecords {
            guard let asset = delegate.assets[record.ref] else {
                unsupported.insert("clip with missing media")
                continue
            }
            let sourceStart = max(0, record.start - asset.start)
            let availableDuration = asset.duration - sourceStart
            let duration = record.duration ?? availableDuration
            guard duration > 0, availableDuration > 0 else {
                unsupported.insert("zero-length clip")
                continue
            }
            if let lane = record.lane {
                audioClips.append(
                    FCPXMLImportedAudioClip(
                        mediaURL: asset.url,
                        sourceStart: sourceStart,
                        duration: min(duration, availableDuration),
                        timelineStart: record.offset,
                        lane: lane
                    )
                )
            } else {
                clips.append(
                    FCPXMLImportedClip(
                        mediaURL: asset.url,
                        sourceStart: sourceStart,
                        duration: min(duration, availableDuration),
                        timelineStart: record.offset
                    )
                )
            }
        }
        guard !clips.isEmpty || !audioClips.isEmpty else {
            throw FCPXMLError.noClips
        }
        return FCPXMLImportResult(
            clips: clips,
            audioClips: audioClips,
            unsupportedElements: unsupported.sorted(),
            frameRate: delegate.frameRate
        )
    }

    private static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}

private nonisolated struct FCPXMLAssetRecord {
    let url: URL
    let start: Double
    let duration: Double
}

private nonisolated struct FCPXMLClipRecord {
    let ref: String
    let start: Double
    let duration: Double?
    let offset: Double
    let lane: Int?
}

private nonisolated final class FCPXMLImportDelegate: NSObject, XMLParserDelegate {
    private static let unsupportedSpineElements: Set<String> = [
        "gap", "transition", "title", "clip", "video", "audio", "ref-clip", "sync-clip", "multicam-clip"
    ]

    var assets: [String: FCPXMLAssetRecord] = [:]
    var clipRecords: [FCPXMLClipRecord] = []
    var unsupportedElements: Set<String> = []
    var frameRate: Double?

    private var spineDepth = 0
    private var currentAssetID: String?
    private var currentAssetStart: Double = 0
    private var currentAssetDuration: Double = 0

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        switch elementName {
        case "format":
            if let frameDuration = attributeDict["frameDuration"],
               let duration = FCPXML.seconds(from: frameDuration),
               duration > 0 {
                frameRate = 1 / duration
            }
        case "asset":
            currentAssetID = attributeDict["id"]
            currentAssetStart = attributeDict["start"].flatMap(FCPXML.seconds(from:)) ?? 0
            currentAssetDuration = attributeDict["duration"].flatMap(FCPXML.seconds(from:)) ?? 0
        case "media-rep":
            if let assetID = currentAssetID,
               let source = attributeDict["src"],
               let url = URL(string: source) {
                assets[assetID] = FCPXMLAssetRecord(
                    url: url,
                    start: currentAssetStart,
                    duration: currentAssetDuration
                )
            }
        case "spine":
            spineDepth += 1
        case "asset-clip":
            guard spineDepth == 1 else { return }
            guard let ref = attributeDict["ref"],
                  let start = attributeDict["start"].flatMap(FCPXML.seconds(from:)) else {
                unsupportedElements.insert("clip without source range")
                return
            }
            clipRecords.append(
                FCPXMLClipRecord(
                    ref: ref,
                    start: start,
                    duration: attributeDict["duration"].flatMap(FCPXML.seconds(from:)),
                    offset: attributeDict["offset"].flatMap(FCPXML.seconds(from:)) ?? 0,
                    lane: attributeDict["lane"].flatMap(Int.init)
                )
            )
        default:
            if spineDepth == 1, Self.unsupportedSpineElements.contains(elementName) {
                unsupportedElements.insert(elementName)
            }
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if elementName == "spine" {
            spineDepth = max(0, spineDepth - 1)
        }
        if elementName == "asset" {
            currentAssetID = nil
        }
    }
}
