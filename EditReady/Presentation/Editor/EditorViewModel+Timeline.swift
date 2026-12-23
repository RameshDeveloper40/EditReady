import Foundation

extension EditorViewModel {
    func deleteSelectedClip() async -> AgentActionOutcome {
        if let selectedTitleID {
            await deleteTitle(id: selectedTitleID)
            return .performed
        }
        if let selectedAudioClipID {
            await deleteAudioClip(id: selectedAudioClipID)
            return .performed
        }
        guard !selectedClipIDs.isEmpty else {
            return .skipped("Select a clip, audio clip or title first.")
        }
        await deleteClips(ids: selectedClipIDs)
        return .performed
    }

    func deleteClips(ids: Set<UUID>) async {
        guard !ids.isEmpty else { return }
        recordHistory()
        for id in ids {
            timeline.delete(clipID: id)
        }
        selectedClipIDs.subtract(ids)
        await persistAndRefresh()
    }

    func deleteClip(id: UUID) async {
        recordHistory()
        timeline.delete(clipID: id)
        selectedClipIDs.remove(id)
        await persistAndRefresh()
    }

    func splitAtPlayhead() async -> AgentActionOutcome {
        guard canSplitAtPlayhead else {
            return .skipped("Nothing to split at the playhead.")
        }
        if selectedAudioClipID != nil {
            return await splitAudioAtPlayhead()
        }
        recordHistory()
        guard timeline.split(at: playheadSeconds) else {
            return .skipped("Nothing to split at the playhead.")
        }
        await persistAndRefresh()
        return .performed
    }

    func moveSelectedClip(offset: Int) async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a clip first.")
        }
        guard canMoveClip(id: selectedClipID, offset: offset) else {
            return .skipped(
                offset < 0
                    ? "The selected clip is already first."
                    : "The selected clip is already last."
            )
        }
        await moveClip(id: selectedClipID, offset: offset)
        return .performed
    }

    func moveClip(id: UUID, offset: Int) async {
        recordHistory()
        timeline.move(clipID: id, offset: offset)
        await persistAndRefresh()
    }

    func canMoveClip(id: UUID, offset: Int) -> Bool {
        guard let index = timeline.index(of: id) else { return false }
        return timeline.clips.indices.contains(index + offset)
    }

    func canMoveSelectedClip(offset: Int) -> Bool {
        guard let selectedClipID else { return false }
        return canMoveClip(id: selectedClipID, offset: offset)
    }

    func trimClip(id: UUID, edge: TimelineClipEdge, by delta: Double) {
        guard let assetID = timeline.clips.first(where: { $0.id == id })?.assetID,
              let asset = assets.first(where: { $0.id == assetID }) else { return }
        if !isTrimming {
            recordHistory()
            isTrimming = true
        }
        timeline.trim(clipID: id, edge: edge, by: delta, assetDuration: asset.duration)
    }

    func commitTrim() async {
        isTrimming = false
        await persistAndRefresh()
    }

    func trimSelectedClip(edge: TimelineClipEdge, by seconds: Double) async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a video clip first.")
        }
        let beforeTrim = timeline
        trimClip(id: selectedClipID, edge: edge, by: seconds)
        await commitTrim()
        return timeline == beforeTrim
            ? .skipped("The selected clip cannot be trimmed further in that direction.")
            : .performed
    }

    func addAudioTrack() async {
        recordHistory()
        timeline.addAudioTrack()
        await persistAndRefresh()
    }

    func removeAudioTrack(at trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex),
              timeline.audioTracks.count > 1 else { return }
        guard timeline.audioTracks[trackIndex].isEmpty else {
            errorMessage = "Delete the clips on this audio track first."
            return
        }
        recordHistory()
        timeline.removeAudioTrack(at: trackIndex)
        await persistAndRefresh()
    }

    func firstAvailableAudioTrackIndex(at time: Double) -> Int? {
        timeline.audioTracks.indices.first { trackIndex in
            !timeline.audioTracks[trackIndex].contains { $0.timelineRange.contains(time) }
        }
    }

    func deleteAudioClip(id: UUID) async {
        recordHistory()
        timeline.deleteAudioClip(id: id)
        if selectedAudioClipID == id { selectedAudioClipID = nil }
        await persistAndRefresh()
    }

    func canMoveAudioClip(id: UUID, toTimelineStart start: Double) -> Bool {
        guard let clip = timeline.audioClip(id: id),
              let trackIndex = timeline.audioTrackIndex(of: id) else { return false }
        var candidate = clip
        candidate.timelineStart = max(0, start)
        return !timeline.overlapsAudioClip(candidate, trackIndex: trackIndex)
    }

    func moveAudioClip(id: UUID, toTimelineStart start: Double) async {
        guard let clip = timeline.audioClip(id: id), abs(clip.timelineStart - start) > 0.001 else { return }
        guard canMoveAudioClip(id: id, toTimelineStart: start) else {
            errorMessage = "Audio clips cannot overlap on the same track."
            return
        }
        recordHistory()
        timeline.moveAudioClip(id: id, toTimelineStart: start)
        await persistAndRefresh()
    }

    func trimAudioClip(id: UUID, edge: TimelineClipEdge, by delta: Double) {
        guard let assetID = timeline.audioClip(id: id)?.assetID,
              let asset = assets.first(where: { $0.id == assetID }) else { return }
        if !isTrimming {
            recordHistory()
            isTrimming = true
        }
        timeline.trimAudioClip(id: id, edge: edge, by: delta, assetDuration: asset.duration)
    }

    func splitAudioAtPlayhead() async -> AgentActionOutcome {
        guard let selectedAudioClipID, canSplitAtPlayhead else {
            return .skipped("Nothing to split at the playhead.")
        }
        recordHistory()
        guard timeline.splitAudioClip(id: selectedAudioClipID, at: playheadSeconds) else {
            return .skipped("Nothing to split at the playhead.")
        }
        await persistAndRefresh()
        return .performed
    }
}
