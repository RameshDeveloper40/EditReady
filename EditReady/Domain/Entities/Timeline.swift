import Foundation

nonisolated struct TimeRange: Equatable, Sendable {
    var start: Double
    var duration: Double

    init(start: Double, duration: Double) {
        self.start = max(0, start)
        self.duration = max(0, duration)
    }

    var end: Double { start + duration }

    func contains(_ time: Double) -> Bool {
        time >= start && time < end
    }
}

nonisolated struct TimelineClip: Identifiable, Equatable, Sendable {
    let id: UUID
    let assetID: UUID
    var sourceRange: TimeRange

    init(id: UUID = UUID(), assetID: UUID, sourceRange: TimeRange) {
        self.id = id
        self.assetID = assetID
        self.sourceRange = sourceRange
    }

    var duration: Double { sourceRange.duration }
}

nonisolated enum TimelineClipEdge: Sendable {
    case leading
    case trailing
}

nonisolated struct Timeline: Equatable, Sendable {
    private static let minimumClipDuration = 0.05

    private(set) var clips: [TimelineClip]

    init(clips: [TimelineClip] = []) {
        self.clips = clips
    }

    static let empty = Timeline()

    var duration: Double {
        clips.reduce(0) { $0 + $1.duration }
    }

    var isEmpty: Bool { clips.isEmpty }

    func index(of clipID: UUID) -> Int? {
        clips.firstIndex { $0.id == clipID }
    }

    func timelineRange(ofClipAt index: Int) -> TimeRange {
        let start = clips.prefix(index).reduce(0) { $0 + $1.duration }
        return TimeRange(start: start, duration: clips[index].duration)
    }

    mutating func append(_ clip: TimelineClip) {
        clips.append(clip)
    }

    mutating func delete(clipID: UUID) {
        clips.removeAll { $0.id == clipID }
    }

    mutating func move(clipID: UUID, offset: Int) {
        guard let index = index(of: clipID), clips.indices.contains(index + offset) else { return }
        let clip = clips.remove(at: index)
        clips.insert(clip, at: index + offset)
    }

    @discardableResult
    mutating func split(at time: Double) -> Bool {
        guard let index = clips.indices.first(where: { timelineRange(ofClipAt: $0).contains(time) }) else {
            return false
        }
        let clip = clips[index]
        let localTime = time - timelineRange(ofClipAt: index).start
        guard localTime > Self.minimumClipDuration, clip.duration - localTime > Self.minimumClipDuration else {
            return false
        }
        clips[index] = TimelineClip(
            id: clip.id,
            assetID: clip.assetID,
            sourceRange: TimeRange(start: clip.sourceRange.start, duration: localTime)
        )
        clips.insert(
            TimelineClip(
                assetID: clip.assetID,
                sourceRange: TimeRange(start: clip.sourceRange.start + localTime, duration: clip.duration - localTime)
            ),
            at: index + 1
        )
        return true
    }

    mutating func trim(clipID: UUID, edge: TimelineClipEdge, by delta: Double, assetDuration: Double) {
        guard let index = index(of: clipID) else { return }
        let range = clips[index].sourceRange
        switch edge {
        case .leading:
            let newStart = min(max(0, range.start + delta), range.end - Self.minimumClipDuration)
            clips[index].sourceRange = TimeRange(start: newStart, duration: range.end - newStart)
        case .trailing:
            let newEnd = min(max(range.start + Self.minimumClipDuration, range.end + delta), assetDuration)
            clips[index].sourceRange = TimeRange(start: range.start, duration: newEnd - range.start)
        }
    }

    mutating func cutSource(assetID: UUID, range: TimeRange) {
        guard range.duration > 0 else { return }
        var remainingClips: [TimelineClip] = []
        for clip in clips {
            guard clip.assetID == assetID else {
                remainingClips.append(clip)
                continue
            }
            let clipRange = clip.sourceRange
            let overlapStart = max(clipRange.start, range.start)
            let overlapEnd = min(clipRange.end, range.end)
            guard overlapStart < overlapEnd else {
                remainingClips.append(clip)
                continue
            }
            if clipRange.start < overlapStart {
                remainingClips.append(
                    TimelineClip(
                        id: clip.id,
                        assetID: clip.assetID,
                        sourceRange: TimeRange(start: clipRange.start, duration: overlapStart - clipRange.start)
                    )
                )
            }
            if overlapEnd < clipRange.end {
                remainingClips.append(
                    TimelineClip(
                        assetID: clip.assetID,
                        sourceRange: TimeRange(start: overlapEnd, duration: clipRange.end - overlapEnd)
                    )
                )
            }
        }
        clips = remainingClips
    }
}
