import Foundation

extension EditorViewModel {
    @discardableResult
    func detectScenesForSelectedClip() async -> AgentActionOutcome {
        guard let selectedClipID,
              let clip = timeline.clips.first(where: { $0.id == selectedClipID }) else {
            presentNotice("Select a video clip on the timeline first.")
            return .skipped("Select a video clip on the timeline first.")
        }
        do {
            let cuts = try await sceneDetectionService.detectSceneCuts(in: clip.assetID)
            guard !cuts.isEmpty else {
                presentNotice("No scene changes detected in this clip.")
                return .skipped("No scene changes detected in this clip.")
            }
            var candidate = timeline
            var splitCount = 0
            for cut in cuts.sorted(by: >) where candidate.split(clipID: clip.id, atSourceTime: cut) {
                splitCount += 1
            }
            guard splitCount > 0 else {
                presentNotice("No scene changes could be split in this clip.")
                return .skipped("No scene changes could be split in this clip.")
            }
            recordHistory()
            editTimeline { $0 = candidate }
            await persistAndRefresh()
            return .performed
        } catch {
            present(error)
            return .skipped(error.localizedDescription)
        }
    }
}
