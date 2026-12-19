nonisolated struct TimelineHistory {
    private var undoStack: [Timeline] = []
    private var redoStack: [Timeline] = []
    private let maximumDepth = 50

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    mutating func record(_ timeline: Timeline) {
        undoStack.append(timeline)
        if undoStack.count > maximumDepth {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    mutating func undo(current: Timeline) -> Timeline? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        return previous
    }

    mutating func redo(current: Timeline) -> Timeline? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(current)
        return next
    }
}
