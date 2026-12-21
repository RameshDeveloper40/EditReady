import Foundation

extension EditorViewModel {
    var selectedTitle: MotionGraphicsTemplate? {
        timeline.title(id: selectedTitleID)
    }

    var activeTitle: MotionGraphicsTemplate? {
        timeline.activeTitle(at: playheadSeconds)
    }

    func addTitle(style: MotionGraphicsStyle) async {
        recordHistory()
        let title = MotionGraphicsTemplate(style: style, timelineStart: playheadSeconds)
        editTimeline { $0.appendTitle(title) }
        selectTitle(id: title.id)
        await persistAndRefresh()
    }

    func addTitle(text: String) async -> AgentActionOutcome {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else {
            return .skipped("The title text is empty.")
        }
        let videoEnd = timeline.clips.reduce(0.0) { $0 + $1.sourceRange.duration }
        guard timeline.clips.isEmpty || playheadSeconds < videoEnd else {
            return .skipped("The playhead is past the end of the video.")
        }
        recordHistory()
        var title = MotionGraphicsTemplate(style: .title, timelineStart: playheadSeconds)
        title.headline = trimmedText
        if !timeline.clips.isEmpty {
            title.duration = min(title.duration, videoEnd - playheadSeconds)
        }
        editTimeline { $0.appendTitle(title) }
        selectTitle(id: title.id)
        await persistAndRefresh()
        return .performed
    }

    func deleteTitle(id: UUID) async {
        recordHistory()
        editTimeline { $0.deleteTitle(id: id) }
        if selectedTitleID == id {
            selectedTitleID = nil
        }
        await persistAndRefresh()
    }

    func applyTitleEdits(_ editedTitle: MotionGraphicsTemplate) async {
        guard timeline.title(id: editedTitle.id) != nil else { return }
        recordHistory()
        editTimeline { $0.updateTitle(editedTitle) }
        await persistAndRefresh()
    }
}
