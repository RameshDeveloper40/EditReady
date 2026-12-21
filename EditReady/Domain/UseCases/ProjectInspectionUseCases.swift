import Foundation

nonisolated struct DescribeTimelineUseCase {
    func execute(timeline: Timeline, captions: [CaptionCue]) -> String {
        guard !timeline.isEmpty else { return "The timeline is empty. Add media to start editing." }
        var parts = [
            "\(count(timeline.clips.count, "video clip")), \(seconds(timeline.duration))"
        ]
        let audioClipCount = timeline.allAudioClips.count
        if audioClipCount > 0 {
            parts.append(count(audioClipCount, "audio clip"))
        }
        if !timeline.titles.isEmpty {
            parts.append(count(timeline.titles.count, "title"))
        }
        if !captions.isEmpty {
            parts.append(count(captions.count, "caption cue"))
        }
        return "Timeline: " + parts.joined(separator: ", ") + "."
    }

    private func count(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }

    private func seconds(_ value: Double) -> String {
        String(format: "%.1fs", max(0, value))
    }
}

nonisolated struct DescribeMediaUseCase {
    private let maximumListed = 8

    func execute(assets: [MediaAsset]) -> String {
        guard !assets.isEmpty else { return "The media pool is empty." }
        let listed = assets.prefix(maximumListed).map { asset in
            "\(asset.name) (\(asset.kind.rawValue), \(String(format: "%.1fs", max(0, asset.duration))))"
        }
        var summary = "Media pool: \(assets.count) item\(assets.count == 1 ? "" : "s"). "
        summary += listed.joined(separator: ", ")
        if assets.count > maximumListed {
            summary += " and \(assets.count - maximumListed) more"
        }
        return summary + "."
    }
}

nonisolated struct DescribeTranscriptUseCase {
    func execute(transcripts: [UUID: [TranscriptWord]], assets: [MediaAsset]) -> String {
        let populated = transcripts.filter { !$0.value.isEmpty }
        guard !populated.isEmpty else {
            return "No transcript yet. Transcribe media first."
        }
        let totalWords = populated.values.reduce(0) { $0 + $1.count }
        var summary = "Transcript: \(totalWords) word\(totalWords == 1 ? "" : "s") across \(populated.count) media item\(populated.count == 1 ? "" : "s")."
        let lines = populated
            .sorted { $0.value.count > $1.value.count }
            .map { assetID, words -> String in
                let name = assets.first { $0.id == assetID }?.name ?? "Untitled media"
                let speakers = Set(words.compactMap(\.speaker)).sorted()
                let speakerText = speakers.isEmpty ? "" : " Speakers: \(speakers.joined(separator: ", "))."
                return " \(name): \(words.count) words.\(speakerText)"
            }
        if !lines.isEmpty {
            summary += lines.joined()
        }
        return summary
    }
}
