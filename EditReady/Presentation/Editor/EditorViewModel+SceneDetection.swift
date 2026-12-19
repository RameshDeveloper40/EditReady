import Foundation

extension EditorViewModel {
    func detectScenesForSelectedClip() async {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            presentNotice("Select a video clip on the timeline first.")
            return
        }
        do {
            let cuts = try await sceneDetectionService.detectSceneCuts(in: clip.assetID)
            guard !cuts.isEmpty else {
                presentNotice("No scene changes detected in this clip.")
                return
            }
            var candidate = timeline
            var splitCount = 0
            for cut in cuts.sorted(by: >) where candidate.splitSource(at: cut, assetID: clip.assetID) {
                splitCount += 1
            }
            guard splitCount > 0 else {
                presentNotice("No scene changes could be split in this clip.")
                return
            }
            recordHistory()
            editTimeline { $0 = candidate }
            await persistAndRefresh()
        } catch {
            present(error)
        }
    }
}
