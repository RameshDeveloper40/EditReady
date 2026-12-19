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
}
