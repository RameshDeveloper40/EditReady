import Foundation

extension EditorViewModel {
    var selectedClipCorrection: ColorCorrection {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            return .neutral
        }
        return clip.colorCorrection
    }

    var selectedClipLUT: CubeLUT? {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            return nil
        }
        return clip.lut
    }

    func importLUT(from url: URL) async {
        guard let selectedClipID else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let lut = try CubeLUT.parse(text)
            recordHistory()
            editTimeline { $0.setLUT(lut, clipID: selectedClipID) }
            await persistAndRefresh()
        } catch {
            present(error)
        }
    }

    func clearLUT(forClipID clipID: UUID) async {
        recordHistory()
        editTimeline { $0.setLUT(nil, clipID: clipID) }
        await persistAndRefresh()
    }

    func measureSelectedClipScope() async {
        guard let clip = selectedClip else {
            selectedClipScope = nil
            return
        }
        guard let index = timeline.clips.firstIndex(where: { $0.id == clip.id }) else { return }
        let clipRange = timeline.timelineRange(ofClipAt: index)
        let offsetWithinClip = min(max(playheadSeconds - clipRange.start, 0), clipRange.duration)
        let sourceSeconds = clip.freezeFrameTime ?? (clip.sourceRange.start + offsetWithinClip * clip.speed)
        do {
            selectedClipScope = try await frameColorStatisticsProvider.statistics(
                for: clip.assetID,
                at: sourceSeconds
            )
        } catch {
            present(error)
        }
    }

    func adjustColorCorrection(_ correction: ColorCorrection, forClipID clipID: UUID) {
        guard timeline.clips.contains(where: { $0.id == clipID }) else { return }
        if !isAdjustingColor {
            recordHistory()
            isAdjustingColor = true
        }
        editTimeline { $0.setColorCorrection(correction, clipID: clipID) }
        colorPreviewTask?.cancel()
        colorPreviewTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await self?.refreshPreview()
        }
    }

    func commitColorCorrection() async {
        isAdjustingColor = false
        colorPreviewTask?.cancel()
        colorPreviewTask = nil
        await persistAndRefresh()
    }

    func resetColorCorrection(forClipID clipID: UUID) async {
        recordHistory()
        editTimeline { $0.setColorCorrection(.neutral, clipID: clipID) }
        await persistAndRefresh()
    }

    func matchColorToClip(index: Int) async -> AgentActionOutcome {
        guard let selectedClipID,
              let selectedClip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            return .skipped("Select the clip to recolor first.")
        }
        guard index >= 1, index <= timeline.clips.count else {
            return .skipped("There is no clip at position \(index).")
        }
        let referenceClip = timeline.clips[index - 1]
        guard referenceClip.id != selectedClipID else {
            return .skipped("The reference clip is the selected clip.")
        }
        do {
            async let referenceStatistics = frameColorStatisticsProvider.statistics(
                for: referenceClip.assetID,
                at: referenceClip.sourceRange.start
            )
            async let targetStatistics = frameColorStatisticsProvider.statistics(
                for: selectedClip.assetID,
                at: selectedClip.sourceRange.start
            )
            let correction = ComputeColorMatchUseCase().execute(
                reference: try await referenceStatistics,
                target: try await targetStatistics
            )
            adjustColorCorrection(correction, forClipID: selectedClipID)
            await commitColorCorrection()
            return .performed
        } catch {
            return .skipped("Color match failed: \(error.localizedDescription)")
        }
    }
}
