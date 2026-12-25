import Foundation

extension EditorViewModel {
    private var assetDictionary: [UUID: MediaAsset] {
        Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
    }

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
              let asset = assetDictionary[assetID] else { return }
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

    func setAudioTrackEnabled(_ enabled: Bool, trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex) else { return }
        recordHistory()
        timeline.setAudioTrackEnabled(enabled, trackIndex: trackIndex)
        await persistAndRefresh()
    }

    func setAudioTrackMuted(_ muted: Bool, trackIndex: Int) async {
        guard timeline.audioTracks.indices.contains(trackIndex) else { return }
        recordHistory()
        timeline.setAudioTrackMuted(muted, trackIndex: trackIndex)
        await persistAndRefresh()
    }

    func audioTrackSettings(at trackIndex: Int) -> AudioTrackSettings {
        timeline.audioTrackSettings(at: trackIndex)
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
              let asset = assetDictionary[assetID] else { return }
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

    // MARK: - Markers

    func addMarker(name: String, at seconds: Double) async {
        recordHistory()
        editTimeline { $0.addMarker(TimelineMarker(name: name, time: seconds)) }
        await persistAndRefresh()
    }

    func deleteMarker(id: UUID) async {
        guard timeline.markers.contains(where: { $0.id == id }) else { return }
        recordHistory()
        editTimeline { $0.removeMarker(id: id) }
        await persistAndRefresh()
    }

    func toggleDucking(forAudioClipID clipID: UUID) async {
        guard let clip = timeline.audioClip(id: clipID) else { return }
        recordHistory()
        editTimeline { $0.setDucking(clip.ducking == nil ? .default : nil, audioClipID: clipID) }
        await persistAndRefresh()
    }

    func updateDucking(_ settings: AudioDuckingSettings, forAudioClipID clipID: UUID) {
        guard timeline.audioClip(id: clipID) != nil else { return }
        if !isAdjustingDucking {
            recordHistory()
            isAdjustingDucking = true
        }
        editTimeline { $0.setDucking(settings, audioClipID: clipID) }
    }

    func commitDucking() async {
        isAdjustingDucking = false
        await persistAndRefresh()
    }

    // MARK: - Overlay (V2) clips

    var overlayClips: [TimelineOverlayClip] {
        timeline.overlayClips
    }

    var selectedOverlayClipID: UUID? {
        get { selectedOverlayClipIDs.count == 1 ? selectedOverlayClipIDs.first : nil }
        set { selectedOverlayClipIDs = newValue.map { [$0] } ?? [] }
    }

    func selectOverlayClip(id: UUID) {
        selectedOverlayClipID = id
        selectedAudioClipID = nil
        selectedClipIDs = []
        selectedTitleID = nil
    }

    func toggleOverlayClipSelection(id: UUID, extending: Bool) {
        if extending {
            if selectedOverlayClipIDs.contains(id) {
                selectedOverlayClipIDs.remove(id)
            } else {
                selectedOverlayClipIDs.insert(id)
            }
        } else {
            selectedOverlayClipID = id
        }
    }

    func addOverlayClip(at time: Double, assetID: UUID, sourceRange: TimeRange) async {
        recordHistory()
        let clip = TimelineOverlayClip(
            assetID: assetID,
            sourceRange: sourceRange,
            timelineStart: max(0, time)
        )
        guard timeline.appendOverlayClip(clip) else {
            errorMessage = "Overlay clip would overlap another overlay clip."
            return
        }
        await persistAndRefresh()
    }

    func deleteOverlayClip(id: UUID) async {
        recordHistory()
        timeline.deleteOverlayClip(id: id)
        selectedOverlayClipIDs.remove(id)
        if selectedOverlayClipID == id { selectedOverlayClipID = nil }
        await persistAndRefresh()
    }

    func deleteSelectedOverlayClip() async -> AgentActionOutcome {
        guard !selectedOverlayClipIDs.isEmpty else {
            return .skipped("Select an overlay clip first.")
        }
        await deleteOverlayClips(ids: selectedOverlayClipIDs)
        return .performed
    }

    func deleteOverlayClips(ids: Set<UUID>) async {
        guard !ids.isEmpty else { return }
        recordHistory()
        for id in ids {
            timeline.deleteOverlayClip(id: id)
        }
        selectedOverlayClipIDs.subtract(ids)
        await persistAndRefresh()
    }

    func moveOverlayClip(id: UUID, toTimelineStart start: Double) async {
        guard let clip = timeline.overlayClip(id: id),
              abs(clip.timelineStart - start) > 0.001 else { return }
        guard timeline.canMoveOverlayClip(id: id, toTimelineStart: start) else {
            errorMessage = "Overlay clips cannot overlap."
            return
        }
        recordHistory()
        timeline.moveOverlayClip(id: id, toTimelineStart: start)
        await persistAndRefresh()
    }

    func trimOverlayClip(id: UUID, edge: TimelineClipEdge, by delta: Double) {
        guard let assetID = timeline.overlayClip(id: id)?.assetID,
              let asset = assetDictionary[assetID] else { return }
        if !isTrimming {
            recordHistory()
            isTrimming = true
        }
        timeline.trimOverlayClip(id: id, edge: edge, by: delta, assetDuration: asset.duration)
    }

    func commitOverlayTrim() async {
        isTrimming = false
        await persistAndRefresh()
    }

    func canSplitOverlayAtPlayhead() -> Bool {
        guard let selectedOverlayClipID,
              timeline.canSplitOverlayClip(id: selectedOverlayClipID, at: playheadSeconds) else {
            return false
        }
        return true
    }

    func splitOverlayAtPlayhead() async -> AgentActionOutcome {
        guard canSplitOverlayAtPlayhead() else {
            return .skipped("Nothing to split at the playhead.")
        }
        recordHistory()
        guard timeline.splitOverlayClip(id: selectedOverlayClipID!, at: playheadSeconds) else {
            return .skipped("Nothing to split at the playhead.")
        }
        await persistAndRefresh()
        return .performed
    }

    func setOverlayColorCorrection(_ correction: ColorCorrection, clipID: UUID) {
        recordHistory()
        timeline.setOverlayColorCorrection(correction, clipID: clipID)
        Task { await persistAndRefresh() }
    }
}
