import Foundation
import SwiftData
import Testing
@testable import EditReady

@MainActor
final class StubTimelineVersionRepository: TimelineVersionRepository {
    var versions: [TimelineVersion] = []
    var savedVersions: [TimelineVersion] = []
    var deletedVersionIDs: [UUID] = []
    var loadError: Error?
    var saveError: Error?
    var deleteError: Error?

    @MainActor
    func loadVersions() async throws -> [TimelineVersion] {
        if let loadError { throw loadError }
        return versions.sorted { $0.createdAt > $1.createdAt }
    }

    @MainActor
    func save(_ version: TimelineVersion) async throws {
        if let saveError { throw saveError }
        savedVersions.append(version)
        versions.append(version)
    }

    @MainActor
    func delete(versionID: UUID) async throws {
        if let deleteError { throw deleteError }
        deletedVersionIDs.append(versionID)
        versions.removeAll { $0.id == versionID }
    }
}

private struct VersionTestFailure: LocalizedError {
    var errorDescription: String? { "Version test failure" }
}

@Suite("Timeline version snapshots")
struct TimelineVersionSnapshotTests {
    @Test func timelineRoundTripsThroughJSON() throws {
        let audioClip = TimelineAudioClip(
            assetID: UUID(),
            sourceRange: TimeRange(start: 0.5, duration: 2),
            timelineStart: 3
        )
        let title = MotionGraphicsTemplate(
            style: .lowerThird,
            headline: "Ada Lovelace",
            subheadline: "Mathematician",
            accentColor: RGBAColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.8),
            textColor: RGBAColor(red: 1, green: 0.9, blue: 0.8),
            timelineStart: 1.5,
            duration: 4
        )
        let timeline = Timeline(
            clips: [
                TimelineClip(
                    assetID: UUID(),
                    sourceRange: TimeRange(start: 1, duration: 2.5),
                    colorCorrection: ColorCorrection(exposure: 0.5, contrast: 1.2, saturation: 0.8, temperature: -30)
                ),
                TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 4))
            ],
            audioTracks: [[audioClip], []],
            titles: [title]
        )

        let encodedTimeline = try JSONEncoder().encode(timeline)
        let decodedTimeline = try JSONDecoder().decode(Timeline.self, from: encodedTimeline)

        #expect(decodedTimeline == timeline)
        #expect(decodedTimeline.audioTracks.count == 2)
        #expect(decodedTimeline.titles.first?.style == .lowerThird)
        #expect(decodedTimeline.clips.first?.colorCorrection.temperature == -30)
    }

    @Test func decodingEmptyAudioTracksKeepsOneTrack() throws {
        let jsonData = Data(#"{"clips":[],"audioTracks":[],"titles":[]}"#.utf8)
        let timeline = try JSONDecoder().decode(Timeline.self, from: jsonData)

        #expect(timeline.audioTracks == [[]])
    }

    @Test func decodingOlderSnapshotFillsMissingFieldsWithDefaults() throws {
        let clipID = UUID()
        let assetID = UUID()
        let jsonData = Data(
            #"{"clips":[{"id":"\#(clipID)","assetID":"\#(assetID)","sourceRange":{"start":1,"duration":2}}]}"#.utf8
        )

        let timeline = try JSONDecoder().decode(Timeline.self, from: jsonData)

        #expect(timeline.clips.count == 1)
        #expect(timeline.clips.first?.id == clipID)
        #expect(timeline.clips.first?.colorCorrection == .neutral)
        #expect(timeline.audioTracks == [[]])
        #expect(timeline.titles.isEmpty)
    }
}

@Suite("Version pruning")
struct VersionPruningTests {
    private func makeVersion(kind: TimelineVersionKind, ageInHours: Double) -> TimelineVersion {
        TimelineVersion(
            kind: kind,
            timeline: .empty,
            createdAt: Date(timeIntervalSinceReferenceDate: ageInHours * 3600)
        )
    }

    @Test func keepsTwentyNewestAutomaticVersions() {
        let versions = (0..<25).map { index in
            makeVersion(kind: .automatic, ageInHours: Double(index))
        }

        let prunedIDs = PruneAutomaticVersionsUseCase().execute(versions: versions)

        #expect(prunedIDs.count == 5)
        let oldestIDs = Set(versions.sorted { $0.createdAt < $1.createdAt }.prefix(5).map(\.id))
        #expect(Set(prunedIDs) == oldestIDs)
    }

    @Test func neverPrunesManualVersions() {
        let manualVersions = (0..<30).map { index in
            makeVersion(kind: .manual, ageInHours: Double(index))
        }
        let automaticVersions = (0..<22).map { index in
            makeVersion(kind: .automatic, ageInHours: Double(index) + 100)
        }

        let prunedIDs = PruneAutomaticVersionsUseCase().execute(versions: manualVersions + automaticVersions)

        #expect(prunedIDs.count == 2)
        #expect(Set(prunedIDs).isDisjoint(with: Set(manualVersions.map(\.id))))
    }

    @Test func prunesNothingAtTheLimit() {
        let versions = (0..<20).map { index in
            makeVersion(kind: .automatic, ageInHours: Double(index))
        }

        #expect(PruneAutomaticVersionsUseCase().execute(versions: versions).isEmpty)
    }

    @Test func prunesSameIDsWhenTimestampsMatch() {
        let sharedDate = Date(timeIntervalSinceReferenceDate: 0)
        let versions = (0..<22).map { _ in
            TimelineVersion(kind: .automatic, timeline: .empty, createdAt: sharedDate)
        }

        let prunedIDs = PruneAutomaticVersionsUseCase().execute(versions: versions)
        let reversedPrunedIDs = PruneAutomaticVersionsUseCase().execute(versions: versions.reversed())

        #expect(prunedIDs.count == 2)
        #expect(prunedIDs == reversedPrunedIDs)
    }
}

@Suite("Checkpoint naming")
struct CheckpointNamingTests {
    @Test func trimsWhitespace() throws {
        let name = try CreateCheckpointUseCase().execute(proposedName: "  Opening scene \n")

        #expect(name == "Opening scene")
    }

    @Test func capsLengthAtMaximum() throws {
        let longName = String(repeating: "a", count: 200)

        let name = try CreateCheckpointUseCase().execute(proposedName: longName)

        #expect(name.count == CreateCheckpointUseCase.maximumLength)
    }

    @Test func rejectsEmptyName() {
        #expect(throws: CheckpointNameError.self) {
            try CreateCheckpointUseCase().execute(proposedName: " \n ")
        }
        #expect(CheckpointNameError.empty.errorDescription == "Checkpoint name cannot be empty.")
    }
}

@Suite("Timeline version persistence")
@MainActor
struct TimelineVersionPersistenceTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: TimelineVersionModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @Test func versionsRoundTripThroughSwiftData() async throws {
        let container = try makeContainer()
        let repository = SwiftDataTimelineVersionRepository(modelContext: container.mainContext)
        let timeline = Timeline(
            clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2))],
            audioTracks: [
                [TimelineAudioClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1), timelineStart: 2)]
            ],
            titles: [MotionGraphicsTemplate(style: .title, timelineStart: 1)]
        )
        let checkpoint = TimelineVersion(name: "Opening", kind: .manual, timeline: timeline)
        let automaticVersion = TimelineVersion(
            kind: .automatic,
            timeline: .empty,
            createdAt: checkpoint.createdAt.addingTimeInterval(60)
        )

        try await repository.save(checkpoint)
        try await repository.save(automaticVersion)

        let loadedVersions = try await repository.loadVersions()
        #expect(loadedVersions == [automaticVersion, checkpoint])
        #expect(loadedVersions.last?.timeline == timeline)

        try await repository.delete(versionID: checkpoint.id)
        let remainingVersions = try await repository.loadVersions()
        #expect(remainingVersions == [automaticVersion])
    }

    @Test func corruptTimelineDataIsSkippedAndOtherVersionsLoad() async throws {
        let container = try makeContainer()
        let modelContext = container.mainContext
        modelContext.insert(
            TimelineVersionModel(
                id: UUID(),
                name: nil,
                kind: TimelineVersionKind.automatic.rawValue,
                timelineData: Data("not a timeline".utf8),
                createdAt: Date()
            )
        )
        let validVersion = TimelineVersion(name: "Kept", kind: .manual, timeline: .empty)
        modelContext.insert(
            TimelineVersionModel(
                id: validVersion.id,
                name: validVersion.name,
                kind: validVersion.kind.rawValue,
                timelineData: try JSONEncoder().encode(validVersion.timeline),
                createdAt: validVersion.createdAt
            )
        )
        try modelContext.save()
        let repository = SwiftDataTimelineVersionRepository(modelContext: modelContext)

        let loadedVersions = try await repository.loadVersions()

        #expect(loadedVersions.count == 1)
        #expect(loadedVersions.first?.id == validVersion.id)
    }

    @Test func unknownStoredKindFallsBackToAutomatic() async throws {
        let container = try makeContainer()
        let modelContext = container.mainContext
        modelContext.insert(
            TimelineVersionModel(
                id: UUID(),
                name: nil,
                kind: "legacy-kind",
                timelineData: try JSONEncoder().encode(Timeline.empty),
                createdAt: Date()
            )
        )
        try modelContext.save()
        let repository = SwiftDataTimelineVersionRepository(modelContext: modelContext)

        let loadedVersions = try await repository.loadVersions()

        #expect(loadedVersions.first?.kind == .automatic)
    }
}

@Suite("Editor versions")
@MainActor
struct EditorVersionTests {
    @Test func loadPopulatesVersionsByKind() async {
        let harness = TestHarness()
        let manualVersion = TimelineVersion(name: "Saved cut", kind: .manual, timeline: .empty)
        let automaticVersion = TimelineVersion(
            kind: .automatic,
            timeline: .empty,
            createdAt: manualVersion.createdAt.addingTimeInterval(60)
        )
        harness.timelineVersionRepository.versions = [manualVersion, automaticVersion]
        let viewModel = harness.makeViewModel()

        await viewModel.load()

        #expect(viewModel.versions.count == 2)
        #expect(viewModel.manualVersions.map(\.id) == [manualVersion.id])
        #expect(viewModel.automaticVersions.map(\.id) == [automaticVersion.id])
        viewModel.tearDown()
    }

    @Test func loadFailureSurfacesVersionError() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.loadError = VersionTestFailure()
        let viewModel = harness.makeViewModel()

        await viewModel.load()

        #expect(viewModel.errorMessage == "Version test failure")
        viewModel.tearDown()
    }

    @Test func createCheckpointSavesNormalizedName() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.createCheckpoint(named: "  Opening scene  ")

        #expect(viewModel.versions.count == 1)
        #expect(viewModel.versions.first?.name == "Opening scene")
        #expect(viewModel.versions.first?.kind == .manual)
        #expect(harness.timelineVersionRepository.savedVersions.count == 1)
        viewModel.tearDown()
    }

    @Test func createCheckpointRejectsEmptyName() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.createCheckpoint(named: "   ")

        #expect(viewModel.noticeMessage == "Checkpoint name cannot be empty.")
        #expect(viewModel.versions.isEmpty)
        #expect(harness.timelineVersionRepository.savedVersions.isEmpty)
        viewModel.tearDown()
    }

    @Test func createCheckpointSaveFailureSurfacesError() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.saveError = VersionTestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.createCheckpoint(named: "Doomed")

        #expect(viewModel.errorMessage == "Version test failure")
        #expect(viewModel.versions.isEmpty)
        viewModel.tearDown()
    }

    @Test func automaticRecordingDedupesEqualSnapshots() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.persistAndRefresh()
        let recordedCount = viewModel.automaticVersions.count
        await viewModel.persistAndRefresh()

        #expect(recordedCount == 1)
        #expect(viewModel.automaticVersions.count == recordedCount)
        viewModel.tearDown()
    }

    @Test func automaticRecordingSaveFailureSurfacesError() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.saveError = VersionTestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.persistAndRefresh()

        #expect(viewModel.errorMessage == "Version test failure")
        #expect(viewModel.automaticVersions.isEmpty)
        viewModel.tearDown()
    }

    @Test func automaticRecordingCapturesChangedTimeline() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.persistAndRefresh()

        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))

        #expect(viewModel.automaticVersions.count == 2)
        #expect(viewModel.automaticVersions.first?.timeline == viewModel.timeline)
        viewModel.tearDown()
    }

    @Test func automaticRecordingPrunesBeyondTheLimit() async {
        let harness = TestHarness()
        let baseDate = Date(timeIntervalSinceReferenceDate: 0)
        let existingVersions = (0..<20).map { index in
            TimelineVersion(
                kind: .automatic,
                timeline: .empty,
                createdAt: baseDate.addingTimeInterval(Double(index))
            )
        }
        harness.timelineVersionRepository.versions = existingVersions
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 1, kind: .video))

        #expect(viewModel.automaticVersions.count == 20)
        #expect(harness.timelineVersionRepository.deletedVersionIDs == [existingVersions[0].id])
        viewModel.tearDown()
    }

    @Test func restoreKeepsCurrentTimelineAndRestoredVersion() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "A", duration: 2, kind: .video))
        let checkpointTimeline = viewModel.timeline
        await viewModel.createCheckpoint(named: "With A")
        let checkpoint = viewModel.manualVersions[0]

        await viewModel.addAssetToTimeline(MediaAsset(name: "B", duration: 3, kind: .video))
        let editedTimeline = viewModel.timeline
        #expect(editedTimeline != checkpointTimeline)

        await viewModel.restore(version: checkpoint)

        #expect(viewModel.timeline == checkpointTimeline)
        #expect(harness.timelineRepository.timeline == checkpointTimeline)
        #expect(viewModel.versions.contains { $0.id == checkpoint.id })
        #expect(!harness.timelineVersionRepository.deletedVersionIDs.contains(checkpoint.id))
        #expect(viewModel.automaticVersions.contains { $0.timeline == editedTimeline })
        viewModel.tearDown()
    }

    @Test func restoringOldAutomaticVersionNeverDeletesIt() async {
        let harness = TestHarness()
        let baseDate = Date(timeIntervalSinceReferenceDate: 0)
        let existingVersions = (0..<25).map { index in
            TimelineVersion(
                kind: .automatic,
                timeline: .empty,
                createdAt: baseDate.addingTimeInterval(Double(index))
            )
        }
        harness.timelineVersionRepository.versions = existingVersions
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let restoredVersion = existingVersions[0]

        await viewModel.restore(version: restoredVersion)

        #expect(viewModel.versions.contains { $0.id == restoredVersion.id })
        #expect(!harness.timelineVersionRepository.deletedVersionIDs.contains(restoredVersion.id))
        viewModel.tearDown()
    }

    @Test func deleteVersionRemovesItEverywhere() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.createCheckpoint(named: "Doomed")
        let checkpointID = viewModel.versions[0].id

        await viewModel.deleteVersion(id: checkpointID)

        #expect(viewModel.versions.isEmpty)
        #expect(harness.timelineVersionRepository.deletedVersionIDs == [checkpointID])
        viewModel.tearDown()
    }

    @Test func deleteVersionFailureSurfacesError() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.deleteError = VersionTestFailure()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.createCheckpoint(named: "Kept")
        let checkpointID = viewModel.versions[0].id

        await viewModel.deleteVersion(id: checkpointID)

        #expect(viewModel.errorMessage == "Version test failure")
        #expect(viewModel.versions.count == 1)
        viewModel.tearDown()
    }
}
