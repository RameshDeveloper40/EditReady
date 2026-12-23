import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Versions panel view")
@MainActor
struct VersionsPanelViewTests {
    @Test func rendersEmptySections() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.manualVersions.isEmpty)
        #expect(viewModel.automaticVersions.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersManualCheckpointOnly() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.createCheckpoint(named: "  Opening scene  ")
        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.manualVersions.map(\.name) == ["Opening scene"])
        #expect(viewModel.automaticVersions.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersAutomaticVersionOnly() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.versions = [
            TimelineVersion(
                kind: .automatic,
                timeline: Timeline(
                    clips: [TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 3))]
                )
            )
        ]
        let viewModel = harness.makeViewModel()

        await viewModel.load()
        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.automaticVersions.count == 1)
        #expect(viewModel.automaticVersions.first?.name == nil)
        #expect(viewModel.manualVersions.isEmpty)
        viewModel.tearDown()
    }

    @Test func rendersMixedSectionsWithRichTimelines() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.versions = [
            TimelineVersion(
                name: "Rough cut",
                kind: .manual,
                timeline: Timeline(
                    clips: [
                        TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 2)),
                        TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 4, duration: 3))
                    ],
                    audioTracks: [
                        [TimelineAudioClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 5), timelineStart: 0)]
                    ],
                    titles: [MotionGraphicsTemplate(style: .title, timelineStart: 1)]
                )
            ),
            TimelineVersion(kind: .automatic, timeline: .empty)
        ]
        let viewModel = harness.makeViewModel()

        await viewModel.load()
        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.manualVersions.count == 1)
        #expect(viewModel.automaticVersions.count == 1)
        #expect(viewModel.manualVersions.first?.timeline.clips.count == 2)
        viewModel.tearDown()
    }

    @Test(arguments: [1, 5, 21])
    func rendersManyAutomaticVersions(count: Int) async {
        let harness = TestHarness()
        let baseDate = Date(timeIntervalSinceReferenceDate: 0)
        harness.timelineVersionRepository.versions = (0..<count).map { index in
            TimelineVersion(
                kind: .automatic,
                timeline: .empty,
                createdAt: baseDate.addingTimeInterval(Double(index) * 60)
            )
        }
        let viewModel = harness.makeViewModel()

        await viewModel.load()
        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.automaticVersions.count == count)
        viewModel.tearDown()
    }

    @Test func rendersNamedVersionWithEmptyTimeline() async {
        let harness = TestHarness()
        harness.timelineVersionRepository.versions = [
            TimelineVersion(name: "Blank slate", kind: .manual, timeline: .empty)
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(VersionsPanelView(viewModel: viewModel))

        #expect(viewModel.manualVersions.first?.name == "Blank slate")
        #expect(viewModel.manualVersions.first?.timeline.clips.isEmpty == true)
        viewModel.tearDown()
    }

    private func waitUntil(_ condition: () -> Bool) {
        for _ in 0..<40 {
            if condition() { return }
            ViewHost.drainRunLoop(seconds: 0.05)
        }
    }


    @Test func rendersAfterRestoreAndDelete() async {
        let harness = TestHarness()
        let restoredClip = TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 4))
        let checkpoint = TimelineVersion(
            name: "Take 1",
            kind: .manual,
            timeline: Timeline(clips: [restoredClip])
        )
        let staleAutomatic = TimelineVersion(kind: .automatic, timeline: .empty)
        harness.timelineVersionRepository.versions = [checkpoint, staleAutomatic]
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        await viewModel.restore(version: checkpoint)
        ViewHost.render(VersionsPanelView(viewModel: viewModel))
        #expect(viewModel.timeline.clips.count == 1)
        #expect(viewModel.automaticVersions.count == 2)

        await viewModel.deleteVersion(id: staleAutomatic.id)
        ViewHost.render(VersionsPanelView(viewModel: viewModel))
        #expect(viewModel.versions.allSatisfy { $0.id != staleAutomatic.id })
        #expect(harness.timelineVersionRepository.deletedVersionIDs.contains(staleAutomatic.id))
        viewModel.tearDown()
    }
}
