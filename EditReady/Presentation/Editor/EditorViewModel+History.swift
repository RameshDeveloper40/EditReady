import Foundation

extension EditorViewModel {
    func undo() async -> AgentActionOutcome {
        guard let previous = history.undo(current: timeline) else {
            return .skipped("Nothing to undo.")
        }
        timeline = previous
        await persistAndRefresh()
        return .performed
    }

    func redo() async -> AgentActionOutcome {
        guard let next = history.redo(current: timeline) else {
            return .skipped("Nothing to redo.")
        }
        timeline = next
        await persistAndRefresh()
        return .performed
    }

    func recordHistory() {
        history.record(timeline)
    }

    func editTimeline(_ change: (inout Timeline) -> Void) {
        change(&timeline)
    }

    func editVersions(_ change: (inout [TimelineVersion]) -> Void) {
        change(&versions)
    }

    func rememberAutomaticSnapshot(_ timeline: Timeline?) {
        lastAutomaticSnapshot = timeline
    }

    func isTimelineAtAutomaticSnapshot() -> Bool {
        timeline == lastAutomaticSnapshot
    }
}
