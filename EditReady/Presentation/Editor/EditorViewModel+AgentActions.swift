import Foundation

extension EditorViewModel: AgentEditorActions {}

extension EditorViewModel {
    func seekPlayhead(seconds: Double) -> AgentActionOutcome {
        guard seconds >= 0, seconds <= timeline.duration else {
            return .skipped("The playhead can only move between 0s and \(timeline.duration)s.")
        }
        seek(to: seconds)
        return .performed
    }

    func splitAt(seconds: Double) async -> AgentActionOutcome {
        guard seconds >= 0, seconds <= timeline.duration else {
            return .skipped("There is nothing at \(seconds)s to split.")
        }
        seek(to: seconds)
        return await splitAtPlayhead()
    }

    func selectClip(at index: Int) -> AgentActionOutcome {
        guard index >= 1, index <= timeline.clips.count else {
            return .skipped("There is no clip at position \(index).")
        }
        selectClip(id: timeline.clips[index - 1].id)
        return .performed
    }

    func selectMedia(at index: Int) -> AgentActionOutcome {
        guard index >= 1, index <= assets.count else {
            return .skipped("There is no media at position \(index).")
        }
        selectAsset(assets[index - 1])
        return .performed
    }

    func removeMedia(named name: String) async -> AgentActionOutcome {
        let matches = assets.filter { $0.name.localizedCaseInsensitiveContains(name) }
        let exactMatches = matches.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        guard let asset = exactMatches.first ?? (matches.count == 1 ? matches.first : nil) else {
            return matches.isEmpty
                ? .skipped("No media named \"\(name)\" in the project.")
                : .skipped("Several media match \"\(name)\". Be more specific.")
        }
        guard !isAssetInUse(asset) else {
            return .skipped("Remove \(asset.name) from the timeline first.")
        }
        await removeAsset(asset)
        return .performed
    }

    func addClip(named name: String) async -> AgentActionOutcome {
        guard let asset = assets.first(where: {
            $0.kind == .video && $0.name.localizedCaseInsensitiveContains(name)
        }) else {
            return .skipped("No video named \"\(name)\" in the project.")
        }
        recordHistory()
        let clip = TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: asset.duration))
        editTimeline { $0.insert(clip, at: playheadSeconds) }
        await persistAndRefresh()
        return .performed
    }

    func addAudio(named name: String) async -> AgentActionOutcome {
        guard let asset = assets.first(where: {
            $0.name.localizedCaseInsensitiveContains(name)
        }) else {
            return .skipped("No media named \"\(name)\" in the project.")
        }
        let videoEnd = timeline.clips.reduce(0.0) { $0 + $1.sourceRange.duration }
        guard timeline.clips.isEmpty || playheadSeconds < videoEnd else {
            return .skipped("The playhead is past the end of the video.")
        }
        guard let trackIndex = firstAvailableAudioTrackIndex(at: playheadSeconds) else {
            return .skipped("Every audio track is occupied at the playhead.")
        }
        let duration = timeline.clips.isEmpty
            ? asset.duration
            : min(asset.duration, videoEnd - playheadSeconds)
        let audioClip = TimelineAudioClip(
            assetID: asset.id,
            sourceRange: TimeRange(start: 0, duration: duration),
            timelineStart: playheadSeconds
        )
        guard !timeline.overlapsAudioClip(audioClip, trackIndex: trackIndex) else {
            return .skipped("That audio track is already occupied at the playhead.")
        }
        recordHistory()
        editTimeline { $0.appendAudioClip(audioClip, trackIndex: trackIndex) }
        await persistAndRefresh()
        return .performed
    }

    func setClipExposure(value: Double) async -> AgentActionOutcome {
        await applyColorChange { $0.exposure = value }
    }

    func setClipContrast(value: Double) async -> AgentActionOutcome {
        await applyColorChange { $0.contrast = value }
    }

    func setClipSaturation(value: Double) async -> AgentActionOutcome {
        await applyColorChange { $0.saturation = value }
    }

    func setClipTemperature(value: Double) async -> AgentActionOutcome {
        await applyColorChange { $0.temperature = value }
    }

    func resetClipColor() async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a clip first.")
        }
        await resetColorCorrection(forClipID: selectedClipID)
        return .performed
    }

    func applyColorCorrectionPreset(_ preset: ColorCorrectionPreset) async -> AgentActionOutcome {
        await applyColorChange { $0 = preset.correction }
    }

    func markIn() async -> AgentActionOutcome {
        await markInAtPlayhead()
        return .performed
    }

    func markOut() async -> AgentActionOutcome {
        await markOutAtPlayhead()
        return .performed
    }

    func clearRange() async -> AgentActionOutcome {
        await clearExportRange()
        return .performed
    }

    func selectAudioClip(track: Int, index: Int) -> AgentActionOutcome {
        let trackIndex = track - 1
        let clipIndex = index - 1
        guard timeline.audioTracks.indices.contains(trackIndex),
              timeline.audioTracks[trackIndex].indices.contains(clipIndex) else {
            return .skipped("There is no audio clip at track \(track), position \(index).")
        }
        selectAudioClip(id: timeline.audioTracks[trackIndex][clipIndex].id)
        return .performed
    }

    func moveSelectedAudioClip(seconds: Double) async -> AgentActionOutcome {
        guard let selectedAudioClipID,
              let clip = timeline.audioClip(id: selectedAudioClipID) else {
            return .skipped("Select an audio clip first.")
        }
        let target = max(0, clip.timelineStart + seconds)
        guard abs(target - clip.timelineStart) > 0.001 else {
            return .skipped("The audio clip is already at that position.")
        }
        guard canMoveAudioClip(id: selectedAudioClipID, toTimelineStart: target) else {
            return .skipped("Audio clips cannot overlap on the same track.")
        }
        await moveAudioClip(id: selectedAudioClipID, toTimelineStart: target)
        return .performed
    }

    func trimSelectedAudioClip(edge: TimelineClipEdge, seconds: Double) async -> AgentActionOutcome {
        guard let selectedAudioClipID else {
            return .skipped("Select an audio clip first.")
        }
        let beforeTrim = timeline.audioClip(id: selectedAudioClipID)?.sourceRange
        trimAudioClip(id: selectedAudioClipID, edge: edge, by: edge == .leading ? seconds : -seconds)
        await commitTrim()
        let afterTrim = timeline.audioClip(id: selectedAudioClipID)?.sourceRange
        return afterTrim == beforeTrim
            ? .skipped("The audio clip cannot be trimmed further in that direction.")
            : .performed
    }

    func createAudioTrack() async -> AgentActionOutcome {
        await addAudioTrack()
        return .performed
    }

    func deleteAudioTrack(index: Int) async -> AgentActionOutcome {
        let trackIndex = index - 1
        guard timeline.audioTracks.indices.contains(trackIndex) else {
            return .skipped("There is no audio track \(index).")
        }
        guard timeline.audioTracks.count > 1 else {
            return .skipped("The timeline needs at least one audio track.")
        }
        guard timeline.audioTracks[trackIndex].isEmpty else {
            return .skipped("Delete the clips on this audio track first.")
        }
        await removeAudioTrack(at: trackIndex)
        return .performed
    }

    func detectScenes() async -> AgentActionOutcome {
        await detectScenesForSelectedClip()
    }

    func setClipSpeed(value: Double) async -> AgentActionOutcome {
        guard selectedClipID != nil else {
            return .skipped("Select a clip first.")
        }
        guard value > 0 else {
            return .skipped("Speed must be greater than zero.")
        }
        setClipSpeed(value)
        await commitClipSpeed()
        return .performed
    }

    func setClipFreezeFrame(frozen: Bool) async -> AgentActionOutcome {
        guard let clip = selectedClip else {
            return .skipped("Select a clip first.")
        }
        setClipFreezeFrame(frozen ? clip.sourceRange.start : nil)
        return .performed
    }

    func addMarkerAtPlayhead(name: String) async -> AgentActionOutcome {
        await addMarker(name: name, at: playheadSeconds)
        return .performed
    }

    func deleteMarker(at index: Int) async -> AgentActionOutcome {
        guard timeline.markers.indices.contains(index - 1) else {
            return .skipped("There is no marker at position \(index).")
        }
        await deleteMarker(id: timeline.markers[index - 1].id)
        return .performed
    }

    private func applyColorChange(_ change: (inout ColorCorrection) -> Void) async -> AgentActionOutcome {
        guard let selectedClipID else {
            return .skipped("Select a clip first.")
        }
        var correction = selectedClipCorrection
        change(&correction)
        adjustColorCorrection(correction, forClipID: selectedClipID)
        await commitColorCorrection()
        return .performed
    }

    private func flashAgentEditedClip() {
        agentEditedClipID = selectedClipID ?? timeline.clips.first?.id
        agentEditClearTask?.cancel()
        agentEditClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.agentEditedClipID = nil
        }
    }

    func setPendingEditPreview(plan: AgentPlan?) {
        guard let plan else {
            pendingPreviewClipIDs = []
            return
        }
        pendingPreviewClipIDs = plan.affectedClipIDs(
            selectedClipID: selectedClipID,
            clips: timeline.clips
        )
    }

    func timelineDescription() -> String {
        DescribeTimelineUseCase().execute(timeline: timeline, captions: captionCues)
    }

    func mediaDescription() -> String {
        DescribeMediaUseCase().execute(assets: assets)
    }

    func transcriptDescription() -> String {
        DescribeTranscriptUseCase().execute(transcripts: transcripts, assets: assets)
    }

    func currentAgentReferences() -> [AgentReference] {
        var references: [AgentReference] = []
        if let selectedClipID,
           let index = timeline.index(of: selectedClipID) {
            let clip = timeline.clips[index]
            let name = assets.first { $0.id == clip.assetID }?.name ?? "Clip"
            references.append(.clip(id: clip.id, name: name, range: timeline.timelineRange(ofClipAt: index)))
        }
        if let selectedAudioClipID,
           let audioClip = timeline.audioClip(id: selectedAudioClipID) {
            let name = assets.first { $0.id == audioClip.assetID }?.name ?? "Audio"
            references.append(.audioClip(id: audioClip.id, name: name, range: audioClip.timelineRange))
        }
        if let selectedTitleID,
           let title = timeline.title(id: selectedTitleID) {
            references.append(.title(id: title.id, name: title.headline, range: title.timelineRange))
        }
        references.append(.playhead(seconds: playheadSeconds))
        return references
    }

    func agentReference(for word: TranscriptWord) -> AgentReference {
        .transcriptWord(wordID: word.id, text: word.text, range: word.sourceRange)
    }

    func agentMentionCandidates() -> [AgentMention] {
        var mentions: [AgentMention] = [
            AgentMention(
                id: "project-\(projectName)",
                label: projectName,
                kind: .project,
                reference: .project(name: projectName)
            )
        ]
        for asset in assets {
            mentions.append(
                AgentMention(
                    id: "asset-\(asset.id.uuidString)",
                    label: asset.name,
                    kind: .asset,
                    reference: .clip(
                        id: asset.id,
                        name: asset.name,
                        range: TimeRange(start: 0, duration: asset.duration)
                    )
                )
            )
        }
        for (index, clip) in timeline.clips.enumerated() {
            let name = assets.first { $0.id == clip.assetID }?.name ?? "Clip"
            mentions.append(
                AgentMention(
                    id: "mention-clip-\(clip.id.uuidString)",
                    label: "\(name) \(index + 1)",
                    kind: .clip,
                    reference: .clip(
                        id: clip.id,
                        name: name,
                        range: timeline.timelineRange(ofClipAt: index)
                    )
                )
            )
        }
        return mentions
    }

    func perform(_ command: AgentCommand) async -> AgentActionOutcome {
        let outcome: AgentActionOutcome
        switch command {
        case .removeFillerWords:
            outcome = await removeFillerWordsFromTranscript()
        case .splitAtPlayhead:
            outcome = await splitAtPlayhead()
        case .deleteSelectedClip:
            outcome = await deleteSelectedClip()
        case .moveSelectedClipLeft:
            outcome = await moveSelectedClip(offset: -1)
        case .moveSelectedClipRight:
            outcome = await moveSelectedClip(offset: 1)
        case .trimSelectedLeading(let seconds):
            outcome = await trimSelectedClip(edge: .leading, by: seconds)
        case .trimSelectedTrailing(let seconds):
            outcome = await trimSelectedClip(edge: .trailing, by: -seconds)
        case .undo:
            outcome = await undo()
        case .redo:
            outcome = await redo()
        case .showCaptions:
            outcome = setCaptionsVisible(true)
        case .hideCaptions:
            outcome = setCaptionsVisible(false)
        case .transcribeSelectedAsset:
            outcome = await transcribeSelectedAsset()
        case .inspectTimeline:
            outcome = .answered(timelineDescription())
        case .inspectMedia:
            outcome = .answered(mediaDescription())
        case .inspectTranscript:
            outcome = .answered(transcriptDescription())
        case .seekPlayhead(let seconds):
            outcome = seekPlayhead(seconds: seconds)
        case .splitAtTime(let seconds):
            outcome = await splitAt(seconds: seconds)
        case .addTitle(let text):
            outcome = await addTitle(text: text)
        case .selectClip(let index):
            outcome = selectClip(at: index)
        case .addClip(let name):
            outcome = await addClip(named: name)
        case .addAudio(let name):
            outcome = await addAudio(named: name)
        case .setTitleText(let text):
            outcome = await setTitleText(text: text)
        case .setTitleColor(let color):
            outcome = await setTitleColor(named: color)
        case .setTitleStyle(let style):
            outcome = await setTitleStyle(style: style)
        case .setClipExposure(let value):
            outcome = await setClipExposure(value: value)
        case .setClipContrast(let value):
            outcome = await setClipContrast(value: value)
        case .setClipSaturation(let value):
            outcome = await setClipSaturation(value: value)
        case .setClipTemperature(let value):
            outcome = await setClipTemperature(value: value)
        case .resetClipColor:
            outcome = await resetClipColor()
        case .applyColorCorrectionPreset(let preset):
            outcome = await applyColorCorrectionPreset(preset)
        case .markIn:
            outcome = await markIn()
        case .markOut:
            outcome = await markOut()
        case .clearRange:
            outcome = await clearRange()
        case .selectAudioClip(let track, let index):
            outcome = selectAudioClip(track: track, index: index)
        case .moveSelectedAudioClip(let seconds):
            outcome = await moveSelectedAudioClip(seconds: seconds)
        case .trimSelectedAudioClip(let edge, let seconds):
            outcome = await trimSelectedAudioClip(edge: edge, seconds: seconds)
        case .createAudioTrack:
            outcome = await createAudioTrack()
        case .deleteAudioTrack(let index):
            outcome = await deleteAudioTrack(index: index)
        case .detectScenes:
            outcome = await detectScenes()
        case .matchColorToClip(let index):
            outcome = await matchColorToClip(index: index)
        case .cleanUpSpeech(let kind, let pacing):
            outcome = await cleanUpSpeech(kind: kind, pacing: pacing)
        case .selectMedia(let index):
            outcome = selectMedia(at: index)
        case .removeMedia(let name):
            outcome = await removeMedia(named: name)
        case .deleteWord(let text):
            outcome = await deleteWordMatching(text: text)
        case .addMarker(let name):
            outcome = await addMarkerAtPlayhead(name: name)
        case .deleteMarker(let index):
            outcome = await deleteMarker(at: index)
        case .setClipSpeed(let value):
            outcome = await setClipSpeed(value: value)
        case .setClipFreezeFrame(let frozen):
            outcome = await setClipFreezeFrame(frozen: frozen)
        }
        if outcome == .performed {
            flashAgentEditedClip()
        }
        return outcome
    }
}
