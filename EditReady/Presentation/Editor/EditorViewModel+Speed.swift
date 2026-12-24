import Foundation

extension EditorViewModel {
    var selectedClip: TimelineClip? {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            return nil
        }
        return clip
    }

    func setClipSpeed(_ speed: Double) {
        guard let selectedClipID else { return }
        if !isAdjustingSpeed {
            recordHistory()
            isAdjustingSpeed = true
        }
        editTimeline { $0.setSpeed(speed, clipID: selectedClipID) }
    }

    func commitClipSpeed() async {
        isAdjustingSpeed = false
        await persistAndRefresh()
    }

    func setClipFreezeFrame(_ time: Double?) {
        guard let selectedClipID else { return }
        recordHistory()
        editTimeline { $0.setFreezeFrame(time, clipID: selectedClipID) }
        Task { await persistAndRefresh() }
    }

    func resetClipSpeed() async {
        guard let selectedClipID else { return }
        recordHistory()
        editTimeline { $0.setSpeed(1.0, clipID: selectedClipID) }
        editTimeline { $0.setFreezeFrame(nil, clipID: selectedClipID) }
        await persistAndRefresh()
    }
}
