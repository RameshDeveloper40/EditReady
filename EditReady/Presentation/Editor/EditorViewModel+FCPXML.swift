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
                timeline: timeline.trimmed(to: effectiveExportRange),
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

    func beginFCPXMLImport(from url: URL) {
        pendingFCPXMLImportURL = url
        isConfirmingFCPXMLImport = true
    }

    func cancelFCPXMLImport() {
        pendingFCPXMLImportURL = nil
        isConfirmingFCPXMLImport = false
    }

    func confirmFCPXMLImport() async {
        guard let url = pendingFCPXMLImportURL else { return }
        pendingFCPXMLImportURL = nil
        isConfirmingFCPXMLImport = false
        await importFCPXML(from: url)
    }

    func importFCPXML(from url: URL) async {
        do {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            let xml = try String(contentsOf: url, encoding: .utf8)
            let result = try FCPXML.parse(xml)

            var assetIDByURL: [URL: UUID] = [:]
            func assetID(for mediaURL: URL) async -> UUID? {
                if let existing = assetIDByURL[mediaURL] { return existing }
                let importedAssets = await importMedia(from: [mediaURL])
                assetIDByURL[mediaURL] = importedAssets.first?.id
                return assetIDByURL[mediaURL]
            }

            var importedClips: [TimelineClip] = []
            var skippedClipCount = 0
            var runningEnd = 0.0
            var droppedGap = false
            for importedClip in result.clips.sorted(by: { $0.timelineStart < $1.timelineStart }) {
                guard let assetID = await assetID(for: importedClip.mediaURL),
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
                if importedClip.timelineStart > runningEnd + 0.001 {
                    droppedGap = true
                }
                importedClips.append(
                    TimelineClip(
                        assetID: assetID,
                        sourceRange: TimeRange(start: importedClip.sourceStart, duration: duration)
                    )
                )
                runningEnd = max(runningEnd, importedClip.timelineStart + duration)
            }

            var importedAudioTracks: [[TimelineAudioClip]] = [[]]
            for audioClip in result.audioClips {
                guard let assetID = await assetID(for: audioClip.mediaURL),
                      let asset = assets.first(where: { $0.id == assetID }) else {
                    skippedClipCount += 1
                    continue
                }
                let availableDuration = max(0, asset.duration - audioClip.sourceStart)
                let duration = min(audioClip.duration, availableDuration)
                guard duration > 0 else {
                    skippedClipCount += 1
                    continue
                }
                let trackIndex = max(0, -audioClip.lane - 1)
                while importedAudioTracks.count <= trackIndex {
                    importedAudioTracks.append([])
                }
                importedAudioTracks[trackIndex].append(
                    TimelineAudioClip(
                        assetID: assetID,
                        sourceRange: TimeRange(start: audioClip.sourceStart, duration: duration),
                        timelineStart: audioClip.timelineStart
                    )
                )
            }
            guard !importedClips.isEmpty || importedAudioTracks.contains(where: { !$0.isEmpty }) else {
                presentNotice("No clips could be imported from the FCPXML file.")
                return
            }
            recordHistory()
            editTimeline { timeline in
                timeline = Timeline(clips: importedClips, audioTracks: importedAudioTracks)
            }
            await persistAndRefresh()

            var notices = result.unsupportedElements
            if skippedClipCount > 0 {
                notices.append("\(skippedClipCount) clip(s) with missing media")
            }
            if droppedGap {
                notices.append("gaps in the video spine (the timeline has no gap track)")
            }
            if !notices.isEmpty {
                presentNotice("FCPXML import skipped unsupported elements: \(notices.joined(separator: ", ")).")
            }
        } catch {
            present(error)
        }
    }

}
