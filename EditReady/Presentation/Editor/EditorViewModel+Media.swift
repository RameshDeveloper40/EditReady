import Foundation
import OSLog

extension EditorViewModel {
    func isAssetInUse(_ asset: MediaAsset) -> Bool {
        if timelineUsesAsset(asset.id) { return true }
        return versions.contains { version in
            version.timeline.clips.contains { $0.assetID == asset.id }
                || version.timeline.audioTracks.contains { track in
                    track.contains { $0.assetID == asset.id }
                }
        }
    }

    private func timelineUsesAsset(_ assetID: UUID) -> Bool {
        timeline.clips.contains { $0.assetID == assetID }
            || timeline.audioTracks.contains { track in track.contains { $0.assetID == assetID } }
    }

    func selectClip(id: UUID) {
        selectedClipIDs = [id]
        selectedAudioClipID = nil
        selectedTitleID = nil
    }

    func toggleClipSelection(id: UUID) {
        selectedAudioClipID = nil
        selectedTitleID = nil
        if selectedClipIDs.contains(id) {
            selectedClipIDs.remove(id)
        } else {
            selectedClipIDs.insert(id)
        }
    }

    func selectAllClips() {
        selectedAudioClipID = nil
        selectedTitleID = nil
        selectedClipIDs = Set(timeline.clips.map(\.id))
    }

    func selectAudioClip(id: UUID) {
        selectedAudioClipID = id
        selectedClipID = nil
        selectedTitleID = nil
    }

    func selectTitle(id: UUID) {
        selectedTitleID = id
        selectedClipID = nil
        selectedAudioClipID = nil
    }

    func selectAsset(_ asset: MediaAsset) {
        selectedAssetID = asset.id
        if transcripts[asset.id] != nil {
            transcriptAssetID = asset.id
        }
    }

    @discardableResult
    func importMedia(from urls: [URL]) async -> [MediaAsset] {
        var importedAssets: [MediaAsset] = []
        for url in urls {
            do {
                importedAssets.append(try await importMediaUseCase.execute(url: url))
            } catch {
                present(error)
            }
        }
        assets.append(contentsOf: importedAssets)
        await loadThumbnails(for: importedAssets)
        await loadWaveforms(for: importedAssets)
        return importedAssets
    }

    func removeAsset(_ asset: MediaAsset) async {
        guard !isAssetInUse(asset) else {
            errorMessage = "This media is used on the timeline. Remove its clips first."
            return
        }
        do {
            try await removeMediaUseCase.execute(assetID: asset.id)
            assets.removeAll { $0.id == asset.id }
            transcripts[asset.id] = nil
            do {
                try await transcriptRepository.deleteTranscript(for: asset.id)
            } catch {
                present(error)
            }
            thumbnails[asset.id] = nil
            waveforms[asset.id] = nil
            if transcriptAssetID == asset.id { transcriptAssetID = nil }
            if selectedAssetID == asset.id { selectedAssetID = nil }
        } catch {
            present(error)
        }
    }

    func mediaURL(for asset: MediaAsset) async -> URL? {
        do {
            return try await resolveMediaURLUseCase.execute(assetID: asset.id)
        } catch {
            present(error)
            return nil
        }
    }

    func addAssetToTimeline(_ asset: MediaAsset) async {
        guard asset.kind == .video else {
            await addAudioAssetToTimeline(asset)
            return
        }
        recordHistory()
        timeline.append(
            TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: asset.duration))
        )
        await persistAndRefresh()
    }

    func addAudioAssetToTimeline(_ asset: MediaAsset) async {
        guard let trackIndex = firstAvailableAudioTrackIndex(at: playheadSeconds) else {
            errorMessage = "Every audio track is occupied at the playhead. Add an audio track first."
            return
        }
        await addAudioAssetToTimeline(asset, trackIndex: trackIndex)
    }

    func addAudioAssetToTimeline(_ asset: MediaAsset, trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex) else {
            errorMessage = "That audio track no longer exists."
            return
        }
        let audioClip = TimelineAudioClip(
            assetID: asset.id,
            sourceRange: TimeRange(start: 0, duration: asset.duration),
            timelineStart: playheadSeconds
        )
        guard !timeline.overlapsAudioClip(audioClip, trackIndex: trackIndex) else {
            errorMessage = "That audio track is already occupied at the playhead."
            return
        }
        recordHistory()
        timeline.appendAudioClip(audioClip, trackIndex: trackIndex)
        selectedAudioClipID = audioClip.id
        selectedClipID = nil
        await persistAndRefresh()
    }

    func waveform(for clip: TimelineClip) -> [Float]? {
        waveforms[clip.assetID]
    }

    func waveform(for audioClip: TimelineAudioClip) -> [Float]? {
        waveforms[audioClip.assetID]
    }

    func loadThumbnails(for assets: [MediaAsset]) async {
        for asset in assets where thumbnails[asset.id] == nil {
            do {
                if let thumbnail = try await thumbnailService.thumbnail(for: asset.id) {
                    thumbnails[asset.id] = thumbnail
                }
            } catch {
                logger.error(
                    "Thumbnail failed for \(asset.name, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }

    func loadWaveforms(for assets: [MediaAsset]) async {
        for asset in assets where waveforms[asset.id] == nil
            && (asset.kind == .audio || transcripts[asset.id] != nil) {
            do {
                waveforms[asset.id] = try await waveformService.peaks(
                    for: asset.id,
                    bucketCount: Self.waveformBucketCount
                )
            } catch {
                logger.error(
                    "Waveform failed for \(asset.name, privacy: .public): \(error.localizedDescription, privacy: .public)"
                )
            }
        }
    }
}
