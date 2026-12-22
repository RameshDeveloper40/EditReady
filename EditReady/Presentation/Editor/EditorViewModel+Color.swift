import Foundation

extension EditorViewModel {
    var selectedClipCorrection: ColorCorrection {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            return .neutral
        }
        return clip.colorCorrection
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
