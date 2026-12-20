import Foundation

nonisolated struct GenerateEDLUseCase {
    func execute(timeline: Timeline, assets: [MediaAsset], frameRate: Double) -> String {
        let fps = frameRate > 0 ? frameRate : 30
        var lines = ["TITLE: EditReady Export", "FCM: NON-DROP FRAME", ""]
        var eventNumber = 0
        for index in timeline.clips.indices {
            let clip = timeline.clips[index]
            let timelineRange = timeline.timelineRange(ofClipAt: index)
            let assetName = assets.first { $0.id == clip.assetID }?.name ?? "Clip"
            eventNumber += 1
            appendEvent(
                number: eventNumber,
                channel: "V",
                assetName: assetName,
                sourceRange: clip.sourceRange,
                timelineRange: timelineRange,
                fps: fps,
                to: &lines
            )
        }
        for audioClips in timeline.audioTracks {
            for clip in audioClips {
                let assetName = assets.first { $0.id == clip.assetID }?.name ?? "Audio"
                eventNumber += 1
                appendEvent(
                    number: eventNumber,
                    channel: "A",
                    assetName: assetName,
                    sourceRange: clip.sourceRange,
                    timelineRange: clip.timelineRange,
                    fps: fps,
                    to: &lines
                )
            }
        }
        return lines.joined(separator: "\n")
    }

    private func appendEvent(
        number: Int,
        channel: String,
        assetName: String,
        sourceRange: TimeRange,
        timelineRange: TimeRange,
        fps: Double,
        to lines: inout [String]
    ) {
        let reel = Self.reelName(from: assetName)
        lines.append(
            "\(String(format: "%03d", number))  \(reel)  \(channel)     C        "
                + "\(timecode(sourceRange.start, fps)) \(timecode(sourceRange.end, fps)) "
                + "\(timecode(timelineRange.start, fps)) \(timecode(timelineRange.end, fps))"
        )
        lines.append("* FROM CLIP NAME: \(assetName)")
        lines.append("")
    }

    private func timecode(_ seconds: Double, _ frameRate: Double) -> String {
        let nominalRate = max(1, Int(frameRate.rounded()))
        let totalFrames = Int((max(0, seconds) * frameRate).rounded())
        let frames = totalFrames % nominalRate
        let totalSeconds = totalFrames / nominalRate
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds / 60) % 60
        let remainingSeconds = totalSeconds % 60
        return String(format: "%02d:%02d:%02d:%02d", hours, minutes, remainingSeconds, frames)
    }

    private static func reelName(from assetName: String) -> String {
        let sanitized = assetName.uppercased().filter { $0.isLetter || $0.isNumber }
        let prefix = String(sanitized.prefix(8))
        return prefix.isEmpty ? "AX" : prefix.padding(toLength: 8, withPad: " ", startingAt: 0)
    }
}
