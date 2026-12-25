import Foundation

nonisolated struct TimeRange: Equatable, Codable, Sendable {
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

nonisolated struct TimelineClip: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let assetID: UUID
    var sourceRange: TimeRange
    var speed: Double
    var freezeFrameTime: Double?
    var colorCorrection: ColorCorrection
    var lut: CubeLUT?

    init(
        id: UUID = UUID(),
        assetID: UUID,
        sourceRange: TimeRange,
        speed: Double = 1.0,
        freezeFrameTime: Double? = nil,
        colorCorrection: ColorCorrection = .neutral,
        lut: CubeLUT? = nil
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceRange = sourceRange
        self.speed = max(speed, 0.01)
        self.freezeFrameTime = freezeFrameTime.map {
            min(max($0, sourceRange.start), sourceRange.end)
        }
        self.colorCorrection = colorCorrection
        self.lut = lut
    }

    var duration: Double {
        if freezeFrameTime != nil { return sourceRange.duration }
        return sourceRange.duration / speed
    }

    nonisolated private enum CodingKeys: String, CodingKey {
        case id
        case assetID
        case sourceRange
        case speed
        case freezeFrameTime
        case colorCorrection
        case lut
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            assetID: try container.decode(UUID.self, forKey: .assetID),
            sourceRange: try container.decode(TimeRange.self, forKey: .sourceRange),
            speed: try container.decodeIfPresent(Double.self, forKey: .speed) ?? 1.0,
            freezeFrameTime: try container.decodeIfPresent(Double.self, forKey: .freezeFrameTime),
            colorCorrection: try container.decodeIfPresent(ColorCorrection.self, forKey: .colorCorrection)
                ?? .neutral,
            lut: try container.decodeIfPresent(CubeLUT.self, forKey: .lut)
        )
    }
}

nonisolated struct TimelineAudioClip: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let assetID: UUID
    var sourceRange: TimeRange
    var timelineStart: Double
    var ducking: AudioDuckingSettings?

    init(
        id: UUID = UUID(),
        assetID: UUID,
        sourceRange: TimeRange,
        timelineStart: Double,
        ducking: AudioDuckingSettings? = nil
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceRange = sourceRange
        self.timelineStart = max(0, timelineStart)
        self.ducking = ducking
    }

    var duration: Double { sourceRange.duration }

    var timelineRange: TimeRange {
        TimeRange(start: timelineStart, duration: sourceRange.duration)
    }
}

nonisolated enum TimelineClipEdge: Sendable {
    case leading
    case trailing
}

/// Per-audio-track playback state persisted with the timeline.
nonisolated struct AudioTrackSettings: Equatable, Codable, Sendable {
    var isEnabled: Bool = true
    var isMuted: Bool = false
}

/// A video clip placed on an overlay track (V2) at an absolute timeline position.
/// Unlike V1 sequential clips, overlay clips can overlap the V1 track and each other.
nonisolated struct TimelineOverlayClip: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let assetID: UUID
    var sourceRange: TimeRange
    var timelineStart: Double
    var colorCorrection: ColorCorrection

    init(
        id: UUID = UUID(),
        assetID: UUID,
        sourceRange: TimeRange,
        timelineStart: Double,
        colorCorrection: ColorCorrection = .neutral
    ) {
        self.id = id
        self.assetID = assetID
        self.sourceRange = sourceRange
        self.timelineStart = max(0, timelineStart)
        self.colorCorrection = colorCorrection
    }

    var duration: Double { sourceRange.duration }

    var timelineRange: TimeRange {
        TimeRange(start: timelineStart, duration: sourceRange.duration)
    }

    nonisolated private enum CodingKeys: String, CodingKey {
        case id
        case assetID
        case sourceRange
        case timelineStart
        case colorCorrection
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            assetID: try container.decode(UUID.self, forKey: .assetID),
            sourceRange: try container.decode(TimeRange.self, forKey: .sourceRange),
            timelineStart: try container.decode(Double.self, forKey: .timelineStart),
            colorCorrection: try container.decodeIfPresent(ColorCorrection.self, forKey: .colorCorrection) ?? .neutral
        )
    }
}

/// A named point on the timeline, kept sorted by time inside `Timeline`.
nonisolated struct TimelineMarker: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    var name: String
    var time: Double

    init(id: UUID = UUID(), name: String, time: Double) {
        self.id = id
        self.name = name.isEmpty ? "Marker" : name
        self.time = max(0, time)
    }
}

nonisolated struct Timeline: Equatable, Codable, Sendable {
    private static let minimumClipDuration = 0.05

    let id: UUID
    var name: String

    private(set) var clips: [TimelineClip]
    private(set) var audioTracks: [[TimelineAudioClip]]
    private(set) var audioTrackSettings: [Int: AudioTrackSettings]
    private(set) var overlayClips: [TimelineOverlayClip]
    private(set) var titles: [MotionGraphicsTemplate]
    private(set) var markers: [TimelineMarker]

    init(
        id: UUID = UUID(),
        name: String = "Main",
        clips: [TimelineClip] = [],
        audioTracks: [[TimelineAudioClip]] = [],
        audioTrackSettings: [Int: AudioTrackSettings] = [:],
        overlayClips: [TimelineOverlayClip] = [],
        titles: [MotionGraphicsTemplate] = [],
        markers: [TimelineMarker] = []
    ) {
        self.id = id
        self.name = name
        self.clips = clips
        self.audioTracks = audioTracks.isEmpty ? [[]] : audioTracks
        self.audioTrackSettings = audioTrackSettings
        self.overlayClips = overlayClips
        self.titles = titles
        self.markers = markers.sorted { $0.time < $1.time }
    }

    nonisolated private enum CodingKeys: String, CodingKey {
        case id
        case name
        case clips
        case audioTracks
        case audioTrackSettings
        case overlayClips
        case titles
        case markers
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            name: try container.decodeIfPresent(String.self, forKey: .name) ?? "Main",
            clips: try container.decodeIfPresent([TimelineClip].self, forKey: .clips) ?? [],
            audioTracks: try container.decodeIfPresent([[TimelineAudioClip]].self, forKey: .audioTracks) ?? [],
            audioTrackSettings: try container.decodeIfPresent([Int: AudioTrackSettings].self, forKey: .audioTrackSettings) ?? [:],
            overlayClips: try container.decodeIfPresent([TimelineOverlayClip].self, forKey: .overlayClips) ?? [],
            titles: try container.decodeIfPresent([MotionGraphicsTemplate].self, forKey: .titles) ?? [],
            markers: try container.decodeIfPresent([TimelineMarker].self, forKey: .markers) ?? []
        )
    }

    static let empty = Timeline()

    var videoDuration: Double {
        clips.reduce(0) { $0 + $1.duration }
    }

    var allAudioClips: [TimelineAudioClip] {
        audioTracks.flatMap { $0 }
    }

    var allOverlayClips: [TimelineOverlayClip] {
        overlayClips
    }

    var duration: Double {
        max(
            videoDuration,
            allOverlayClips.map(\.timelineRange.end).max() ?? 0,
            allAudioClips.map(\.timelineRange.end).max() ?? 0,
            titles.map(\.timelineRange.end).max() ?? 0
        )
    }

    var isEmpty: Bool {
        clips.isEmpty && allAudioClips.isEmpty && overlayClips.isEmpty
    }

    func trimmed(to range: TimeRange?) -> Timeline {
        guard let range, range.duration > 0 else { return self }
        let rangeStart = range.start
        let rangeEnd = range.end
        var trimmedClips: [TimelineClip] = []
        for index in clips.indices {
            let clip = clips[index]
            let clipRange = timelineRange(ofClipAt: index)
            let overlapStart = max(clipRange.start, rangeStart)
            let overlapEnd = min(clipRange.end, rangeEnd)
            guard overlapEnd > overlapStart else { continue }
            trimmedClips.append(
                TimelineClip(
                    id: clip.id,
                    assetID: clip.assetID,
                    sourceRange: TimeRange(
                        start: clip.sourceRange.start + (overlapStart - clipRange.start),
                        duration: overlapEnd - overlapStart
                    ),
                    colorCorrection: clip.colorCorrection,
                    lut: clip.lut
                )
            )
        }
        let trimmedAudioTracks = audioTracks.map { track in
            track.compactMap { clip -> TimelineAudioClip? in
                let clipRange = clip.timelineRange
                let overlapStart = max(clipRange.start, rangeStart)
                let overlapEnd = min(clipRange.end, rangeEnd)
                guard overlapEnd > overlapStart else { return nil }
                return TimelineAudioClip(
                    id: clip.id,
                    assetID: clip.assetID,
                    sourceRange: TimeRange(
                        start: clip.sourceRange.start + (overlapStart - clipRange.start),
                        duration: overlapEnd - overlapStart
                    ),
                    timelineStart: overlapStart - rangeStart
                )
            }
        }
        let trimmedTitles = titles.compactMap { title -> MotionGraphicsTemplate? in
            let overlapStart = max(title.timelineStart, rangeStart)
            let overlapEnd = min(title.timelineRange.end, rangeEnd)
            guard overlapEnd > overlapStart else { return nil }
            var trimmedTitle = title
            trimmedTitle.timelineStart = overlapStart - rangeStart
            trimmedTitle.duration = overlapEnd - overlapStart
            return trimmedTitle
        }
        let trimmedOverlays = overlayClips.compactMap { clip -> TimelineOverlayClip? in
            let clipRange = clip.timelineRange
            let overlapStart = max(clipRange.start, rangeStart)
            let overlapEnd = min(clipRange.end, rangeEnd)
            guard overlapEnd > overlapStart else { return nil }
            return TimelineOverlayClip(
                id: clip.id,
                assetID: clip.assetID,
                sourceRange: TimeRange(
                    start: clip.sourceRange.start + (overlapStart - clipRange.start),
                    duration: overlapEnd - overlapStart
                ),
                timelineStart: overlapStart - rangeStart,
                colorCorrection: clip.colorCorrection
            )
        }
        let trimmedMarkers = markers.compactMap { marker -> TimelineMarker? in
            guard range.contains(marker.time) else { return nil }
            return TimelineMarker(id: marker.id, name: marker.name, time: marker.time - rangeStart)
        }
        return Timeline(
            clips: trimmedClips,
            audioTracks: trimmedAudioTracks,
            audioTrackSettings: audioTrackSettings,
            overlayClips: trimmedOverlays,
            titles: trimmedTitles,
            markers: trimmedMarkers
        )
    }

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

    mutating func addMarker(_ marker: TimelineMarker) {
        markers.append(marker)
        markers.sort { $0.time < $1.time }
    }

    mutating func removeMarker(id: UUID) {
        markers.removeAll { $0.id == id }
    }

    mutating func setDucking(_ ducking: AudioDuckingSettings?, audioClipID: UUID) {
        for trackIndex in audioTracks.indices {
            guard let clipIndex = audioTracks[trackIndex].firstIndex(where: { $0.id == audioClipID }) else { continue }
            audioTracks[trackIndex][clipIndex].ducking = ducking
            return
        }
    }

    mutating func delete(clipID: UUID) {
        clips.removeAll { $0.id == clipID }
    }

    mutating func move(clipID: UUID, offset: Int) {
        guard let index = index(of: clipID), clips.indices.contains(index + offset) else { return }
        let clip = clips.remove(at: index)
        clips.insert(clip, at: index + offset)
    }

    func canSplit(at time: Double) -> Bool {
        guard let index = clips.indices.first(where: { timelineRange(ofClipAt: $0).contains(time) }) else {
            return false
        }
        return canSplit(clipAt: index, at: time)
    }

    private func canSplit(clipAt index: Int, at time: Double) -> Bool {
        let localTime = time - timelineRange(ofClipAt: index).start
        return localTime > Self.minimumClipDuration
            && clips[index].duration - localTime > Self.minimumClipDuration
    }

    @discardableResult
    mutating func split(at time: Double) -> Bool {
        guard let index = clips.indices.first(where: { timelineRange(ofClipAt: $0).contains(time) }),
              canSplit(clipAt: index, at: time) else {
            return false
        }
        let clip = clips[index]
        let clipRange = timelineRange(ofClipAt: index)
        let localTime = time - clipRange.start
        let sourceDelta = localTime * clip.speed
        clips[index] = TimelineClip(
            id: clip.id,
            assetID: clip.assetID,
            sourceRange: TimeRange(start: clip.sourceRange.start, duration: sourceDelta),
            speed: clip.speed,
            freezeFrameTime: clip.freezeFrameTime,
            colorCorrection: clip.colorCorrection
        )
        clips.insert(
            TimelineClip(
                assetID: clip.assetID,
                sourceRange: TimeRange(
                    start: clip.sourceRange.start + sourceDelta,
                    duration: clip.sourceRange.duration - sourceDelta
                ),
                speed: clip.speed,
                freezeFrameTime: clip.freezeFrameTime,
                colorCorrection: clip.colorCorrection
            ),
            at: index + 1
        )
        return true
    }

    mutating func insert(_ clip: TimelineClip, at time: Double) {
        let clampedTime = min(max(0, time), duration)
        if clampedTime > 0, clampedTime < duration {
            _ = split(at: clampedTime)
        }
        var offset = 0.0
        var insertionIndex = clips.count
        for (index, existing) in clips.enumerated() {
            if offset >= clampedTime - 0.001 {
                insertionIndex = index
                break
            }
            offset += existing.sourceRange.duration
        }
        clips.insert(clip, at: insertionIndex)
    }

    mutating func trim(clipID: UUID, edge: TimelineClipEdge, by delta: Double, assetDuration: Double) {
        guard let index = index(of: clipID) else { return }
        let range = clips[index].sourceRange
        let sourceDelta = delta * clips[index].speed
        switch edge {
        case .leading:
            let newStart = min(max(0, range.start + sourceDelta), range.end - Self.minimumClipDuration)
            clips[index].sourceRange = TimeRange(start: newStart, duration: range.end - newStart)
        case .trailing:
            let newEnd = min(max(range.start + Self.minimumClipDuration, range.end + sourceDelta), assetDuration)
            clips[index].sourceRange = TimeRange(start: range.start, duration: newEnd - range.start)
        }
    }

    @discardableResult
    mutating func split(clipID: UUID, atSourceTime sourceTime: Double) -> Bool {
        guard let index = clips.firstIndex(where: {
            $0.id == clipID && $0.sourceRange.contains(sourceTime)
        }) else { return false }
        let clip = clips[index]
        let localTime = sourceTime - clip.sourceRange.start
        guard localTime > Self.minimumClipDuration,
              clip.duration - localTime > Self.minimumClipDuration else { return false }
        clips[index] = TimelineClip(
            id: clip.id,
            assetID: clip.assetID,
            sourceRange: TimeRange(start: clip.sourceRange.start, duration: localTime),
            colorCorrection: clip.colorCorrection
        )
        clips.insert(
            TimelineClip(
                assetID: clip.assetID,
                sourceRange: TimeRange(start: sourceTime, duration: clip.sourceRange.end - sourceTime),
                colorCorrection: clip.colorCorrection
            ),
            at: index + 1
        )
        return true
    }

    mutating func setColorCorrection(_ correction: ColorCorrection, clipID: UUID) {
        guard let index = index(of: clipID) else { return }
        clips[index].colorCorrection = correction
    }

    mutating func setLUT(_ lut: CubeLUT?, clipID: UUID) {
        guard let index = index(of: clipID) else { return }
        clips[index].lut = lut
    }

    mutating func setSpeed(_ speed: Double, clipID: UUID) {
        guard let index = index(of: clipID), speed > 0 else { return }
        clips[index].speed = max(speed, 0.01)
    }

    mutating func setFreezeFrame(_ time: Double?, clipID: UUID) {
        guard let index = index(of: clipID) else { return }
        clips[index].freezeFrameTime = time.map {
            min(max($0, clips[index].sourceRange.start), clips[index].sourceRange.end)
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
                        sourceRange: TimeRange(start: clipRange.start, duration: overlapStart - clipRange.start),
                        colorCorrection: clip.colorCorrection
                    )
                )
            }
            if overlapEnd < clipRange.end {
                remainingClips.append(
                    TimelineClip(
                        assetID: clip.assetID,
                        sourceRange: TimeRange(start: overlapEnd, duration: clipRange.end - overlapEnd),
                        colorCorrection: clip.colorCorrection
                    )
                )
            }
        }
        clips = remainingClips
    }

    func title(id: UUID?) -> MotionGraphicsTemplate? {
        guard let id else { return nil }
        return titles.first { $0.id == id }
    }

    func activeTitle(at time: Double) -> MotionGraphicsTemplate? {
        titles
            .filter { $0.timelineRange.contains(time) }
            .max { $0.timelineStart < $1.timelineStart }
    }

    mutating func appendTitle(_ title: MotionGraphicsTemplate) {
        titles.append(title)
        titles.sort { $0.timelineStart < $1.timelineStart }
    }

    mutating func updateTitle(_ title: MotionGraphicsTemplate) {
        guard let index = titles.firstIndex(where: { $0.id == title.id }) else { return }
        titles[index] = title
        titles.sort { $0.timelineStart < $1.timelineStart }
    }

    mutating func deleteTitle(id: UUID) {
        titles.removeAll { $0.id == id }
    }

    func audioTrackIndex(of clipID: UUID) -> Int? {
        audioTracks.firstIndex { track in track.contains { $0.id == clipID } }
    }

    func audioClip(id: UUID) -> TimelineAudioClip? {
        allAudioClips.first { $0.id == id }
    }

    func overlapsAudioClip(_ clip: TimelineAudioClip, trackIndex: Int) -> Bool {
        guard audioTracks.indices.contains(trackIndex) else { return false }
        return audioTracks[trackIndex].contains { existing in
            existing.id != clip.id
                && clip.timelineStart < existing.timelineRange.end
                && existing.timelineStart < clip.timelineRange.end
        }
    }

    @discardableResult
    mutating func addAudioTrack() -> Int {
        audioTracks.append([])
        return audioTracks.count - 1
    }

    mutating func removeAudioTrack(at index: Int) {
        guard audioTracks.indices.contains(index), audioTracks.count > 1 else { return }
        audioTracks.remove(at: index)
        audioTrackSettings.removeValue(forKey: index)
        var reindexed: [Int: AudioTrackSettings] = [:]
        for (key, value) in audioTrackSettings {
            if key < index {
                reindexed[key] = value
            } else if key > index {
                reindexed[key - 1] = value
            }
        }
        audioTrackSettings = reindexed
    }

    func audioTrackSettings(at trackIndex: Int) -> AudioTrackSettings {
        audioTrackSettings[trackIndex] ?? .init()
    }

    @discardableResult
    mutating func setAudioTrackEnabled(_ enabled: Bool, trackIndex: Int) -> Bool {
        guard audioTracks.indices.contains(trackIndex) else { return false }
        var settings = audioTrackSettings[trackIndex] ?? .init()
        settings.isEnabled = enabled
        audioTrackSettings[trackIndex] = settings
        return true
    }

    @discardableResult
    mutating func setAudioTrackMuted(_ muted: Bool, trackIndex: Int) -> Bool {
        guard audioTracks.indices.contains(trackIndex) else { return false }
        var settings = audioTrackSettings[trackIndex] ?? .init()
        settings.isMuted = muted
        audioTrackSettings[trackIndex] = settings
        return true
    }

    @discardableResult
    mutating func appendAudioClip(_ clip: TimelineAudioClip, trackIndex: Int) -> Bool {
        guard audioTracks.indices.contains(trackIndex),
              !overlapsAudioClip(clip, trackIndex: trackIndex) else { return false }
        audioTracks[trackIndex].append(clip)
        audioTracks[trackIndex].sort { $0.timelineStart < $1.timelineStart }
        return true
    }

    mutating func deleteAudioClip(id: UUID) {
        for trackIndex in audioTracks.indices {
            audioTracks[trackIndex].removeAll { $0.id == id }
        }
    }

    @discardableResult
    mutating func moveAudioClip(id: UUID, toTimelineStart start: Double) -> Bool {
        guard let trackIndex = audioTrackIndex(of: id),
              let clipIndex = audioTracks[trackIndex].firstIndex(where: { $0.id == id }) else { return false }
        var candidate = audioTracks[trackIndex][clipIndex]
        candidate.timelineStart = max(0, start)
        guard !overlapsAudioClip(candidate, trackIndex: trackIndex) else { return false }
        audioTracks[trackIndex][clipIndex] = candidate
        audioTracks[trackIndex].sort { $0.timelineStart < $1.timelineStart }
        return true
    }

    mutating func trimAudioClip(id: UUID, edge: TimelineClipEdge, by delta: Double, assetDuration: Double) {
        guard let trackIndex = audioTrackIndex(of: id),
              let clipIndex = audioTracks[trackIndex].firstIndex(where: { $0.id == id }) else { return }
        let range = audioTracks[trackIndex][clipIndex].sourceRange
        var candidate = audioTracks[trackIndex][clipIndex]
        switch edge {
        case .leading:
            let newStart = min(max(0, range.start + delta), range.end - Self.minimumClipDuration)
            candidate.sourceRange = TimeRange(start: newStart, duration: range.end - newStart)
            candidate.timelineStart = max(0, candidate.timelineStart + (newStart - range.start))
        case .trailing:
            let newEnd = min(max(range.start + Self.minimumClipDuration, range.end + delta), assetDuration)
            candidate.sourceRange = TimeRange(start: range.start, duration: newEnd - range.start)
        }
        guard !overlapsAudioClip(candidate, trackIndex: trackIndex) else { return }
        audioTracks[trackIndex][clipIndex] = candidate
    }

    func canSplitAudioClip(id: UUID, at timelineTime: Double) -> Bool {
        guard let trackIndex = audioTrackIndex(of: id),
              let clipIndex = audioTracks[trackIndex].firstIndex(where: { $0.id == id }) else { return false }
        return canSplitAudioClip(trackIndex: trackIndex, clipIndex: clipIndex, at: timelineTime)
    }

    private func canSplitAudioClip(trackIndex: Int, clipIndex: Int, at timelineTime: Double) -> Bool {
        let clip = audioTracks[trackIndex][clipIndex]
        let localTime = timelineTime - clip.timelineStart
        return localTime > Self.minimumClipDuration
            && clip.sourceRange.duration - localTime > Self.minimumClipDuration
    }

    @discardableResult
    mutating func splitAudioClip(id: UUID, at timelineTime: Double) -> Bool {
        guard let trackIndex = audioTrackIndex(of: id),
              let clipIndex = audioTracks[trackIndex].firstIndex(where: { $0.id == id }),
              canSplitAudioClip(trackIndex: trackIndex, clipIndex: clipIndex, at: timelineTime) else {
            return false
        }
        let clip = audioTracks[trackIndex][clipIndex]
        let localTime = timelineTime - clip.timelineStart
        audioTracks[trackIndex][clipIndex] = TimelineAudioClip(
            id: clip.id,
            assetID: clip.assetID,
            sourceRange: TimeRange(start: clip.sourceRange.start, duration: localTime),
            timelineStart: clip.timelineStart
        )
        audioTracks[trackIndex].insert(
            TimelineAudioClip(
                assetID: clip.assetID,
                sourceRange: TimeRange(
                    start: clip.sourceRange.start + localTime,
                    duration: clip.sourceRange.duration - localTime
                ),
                timelineStart: timelineTime
            ),
            at: clipIndex + 1
        )
        return true
    }

    func overlayClip(id: UUID) -> TimelineOverlayClip? {
        overlayClips.first { $0.id == id }
    }

    func indexOfOverlayClip(id: UUID) -> Int? {
        overlayClips.firstIndex { $0.id == id }
    }

    @discardableResult
    mutating func appendOverlayClip(_ clip: TimelineOverlayClip) -> Bool {
        guard !overlapsOverlayClip(clip) else { return false }
        overlayClips.append(clip)
        overlayClips.sort { $0.timelineStart < $1.timelineStart }
        return true
    }

    mutating func deleteOverlayClip(id: UUID) {
        overlayClips.removeAll { $0.id == id }
    }

    func canMoveOverlayClip(id: UUID, toTimelineStart start: Double) -> Bool {
        guard let clip = overlayClip(id: id) else { return false }
        var candidate = clip
        candidate.timelineStart = max(0, start)
        return !overlapsOverlayClip(candidate, excludingID: id)
    }

    mutating func moveOverlayClip(id: UUID, toTimelineStart start: Double) -> Bool {
        guard canMoveOverlayClip(id: id, toTimelineStart: start) else { return false }
        guard let index = indexOfOverlayClip(id: id) else { return false }
        var candidate = overlayClips[index]
        candidate.timelineStart = max(0, start)
        overlayClips[index] = candidate
        overlayClips.sort { $0.timelineStart < $1.timelineStart }
        return true
    }

    mutating func trimOverlayClip(id: UUID, edge: TimelineClipEdge, by delta: Double, assetDuration: Double) {
        guard let index = indexOfOverlayClip(id: id) else { return }
        let range = overlayClips[index].sourceRange
        var candidate = overlayClips[index]
        switch edge {
        case .leading:
            let newStart = min(max(0, range.start + delta), range.end - Self.minimumClipDuration)
            candidate.sourceRange = TimeRange(start: newStart, duration: range.end - newStart)
            candidate.timelineStart = max(0, candidate.timelineStart + (newStart - range.start))
        case .trailing:
            let newEnd = min(max(range.start + Self.minimumClipDuration, range.end + delta), assetDuration)
            candidate.sourceRange = TimeRange(start: range.start, duration: newEnd - range.start)
        }
        guard !overlapsOverlayClip(candidate, excludingID: id) else { return }
        overlayClips[index] = candidate
    }

    func canSplitOverlayClip(id: UUID, at timelineTime: Double) -> Bool {
        guard let index = indexOfOverlayClip(id: id) else { return false }
        let clip = overlayClips[index]
        let localTime = timelineTime - clip.timelineStart
        return localTime > Self.minimumClipDuration
            && clip.sourceRange.duration - localTime > Self.minimumClipDuration
    }

    @discardableResult
    mutating func splitOverlayClip(id: UUID, at timelineTime: Double) -> Bool {
        guard let index = indexOfOverlayClip(id: id),
              canSplitOverlayClip(id: id, at: timelineTime) else { return false }
        let clip = overlayClips[index]
        let localTime = timelineTime - clip.timelineStart
        overlayClips[index] = TimelineOverlayClip(
            id: clip.id,
            assetID: clip.assetID,
            sourceRange: TimeRange(start: clip.sourceRange.start, duration: localTime),
            timelineStart: clip.timelineStart,
            colorCorrection: clip.colorCorrection
        )
        overlayClips.insert(
            TimelineOverlayClip(
                assetID: clip.assetID,
                sourceRange: TimeRange(
                    start: clip.sourceRange.start + localTime,
                    duration: clip.sourceRange.duration - localTime
                ),
                timelineStart: timelineTime,
                colorCorrection: clip.colorCorrection
            ),
            at: index + 1
        )
        return true
    }

    mutating func setOverlayColorCorrection(_ correction: ColorCorrection, clipID: UUID) {
        guard let index = indexOfOverlayClip(id: clipID) else { return }
        overlayClips[index].colorCorrection = correction
    }

    func overlapsOverlayClip(_ clip: TimelineOverlayClip, excludingID: UUID? = nil) -> Bool {
        return overlayClips.contains { existing in
            existing.id != clip.id
                && existing.id != excludingID
                && clip.timelineStart < existing.timelineRange.end
                && existing.timelineStart < clip.timelineRange.end
        }
    }
}
