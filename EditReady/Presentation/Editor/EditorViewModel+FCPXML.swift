import Foundation

extension EditorViewModel {
    func exportFCPXML(to url: URL) async {
        guard !timeline.isEmpty else {
            presentNotice("Add clips to the timeline before exporting.")
            return
        }
        do {
            var mediaURLs: [UUID: URL] = [:]
            for asset in assets {
                if let mediaURL = try? await resolveMediaURLUseCase.execute(assetID: asset.id) {
                    mediaURLs[asset.id] = mediaURL
                }
            }
            let frameRate = timeline.clips
                .compactMap { clip in assets.first { $0.id == clip.assetID }?.frameRate }
                .first ?? 30
            let document = FCPXML.makeDocument(
                projectName: projectName,
                timeline: timeline,
                assets: assets,
                mediaURLs: mediaURLs,
                frameRate: frameRate
            )
            try await documentExportService.write(document, to: url)
            if !timeline.titles.isEmpty {
                presentNotice("FCPXML export includes video and audio clips. Titles are not included yet.")
            }
        } catch {
            present(error)
        }
    }

    func importFCPXML(from url: URL) async {
        do {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            let xml = try String(contentsOf: url, encoding: .utf8)
            let result = try FCPXML.parse(xml)

            var assetIDByURL: [URL: UUID] = [:]
            var importedClips: [TimelineClip] = []
            var skippedClipCount = 0
            for importedClip in result.clips {
                if assetIDByURL[importedClip.mediaURL] == nil {
                    let importedAssets = await importMedia(from: [importedClip.mediaURL])
                    assetIDByURL[importedClip.mediaURL] = importedAssets.first?.id
                }
                guard let assetID = assetIDByURL[importedClip.mediaURL],
                      let asset = assets.first(where: { $0.id == assetID }) else {
                    skippedClipCount += 1
                    continue
                }
                let availableDuration = max(0, asset.duration - importedClip.sourceStart)
                let duration = min(importedClip.duration, availableDuration)
                guard duration > 0 else {
                    skippedClipCount += 1
                    continue
                }
                importedClips.append(
                    TimelineClip(
                        assetID: assetID,
                        sourceRange: TimeRange(start: importedClip.sourceStart, duration: duration)
                    )
                )
            }
            guard !importedClips.isEmpty else {
                presentNotice("No clips could be imported from the FCPXML file.")
                return
            }
            recordHistory()
            editTimeline { timeline in
                timeline = Timeline(clips: importedClips)
            }
            await persistAndRefresh()

            var notices = result.unsupportedElements
            if skippedClipCount > 0 {
                notices.append("\(skippedClipCount) clip(s) with missing media")
            }
            if !notices.isEmpty {
                presentNotice("FCPXML import skipped unsupported elements: \(notices.joined(separator: ", ")).")
            }
        } catch {
            present(error)
        }
    }

}
