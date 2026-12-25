import Foundation
import Testing
@testable import EditReady

@Suite("Timeline markers")
struct TimelineMarkerDomainTests {
    @Test func markersStaySortedByTime() {
        var timeline = Timeline()
        timeline.addMarker(TimelineMarker(name: "Late", time: 9))
        timeline.addMarker(TimelineMarker(name: "Early", time: 2))
        timeline.addMarker(TimelineMarker(name: "Middle", time: 5))

        #expect(timeline.markers.map(\.name) == ["Early", "Middle", "Late"])
        #expect(timeline.markers.map(\.time) == [2, 5, 9])
    }

    @Test func removeMarkerDeletesOnlyThatMarker() {
        let first = TimelineMarker(name: "First", time: 1)
        let second = TimelineMarker(name: "Second", time: 2)
        var timeline = Timeline(markers: [first, second])

        timeline.removeMarker(id: first.id)

        #expect(timeline.markers == [second])
    }

    @Test func emptyNameBecomesMarkerAndNegativeTimeClampsToZero() {
        let marker = TimelineMarker(name: "", time: -3)
        #expect(marker.name == "Marker")
        #expect(marker.time == 0)
    }

    @Test func markersRoundTripThroughCodable() throws {
        let timeline = Timeline(markers: [
            TimelineMarker(name: "Intro", time: 1.5),
            TimelineMarker(name: "Outro", time: 8)
        ])
        let data = try JSONEncoder().encode(timeline)
        let decoded = try JSONDecoder().decode(Timeline.self, from: data)
        #expect(decoded.markers.map(\.name) == ["Intro", "Outro"])
        #expect(decoded.markers.map(\.time) == [1.5, 8])
    }

    @Test func legacyTimelineWithoutMarkersDecodesWithNone() throws {
        let json = #"{"id":"\#(UUID())","name":"Main","clips":[],"audioTracks":[[]]}"#
            .data(using: .utf8) ?? Data()
        let decoded = try JSONDecoder().decode(Timeline.self, from: json)
        #expect(decoded.markers.isEmpty)
    }

    @Test func trimmedTimelineShiftsMarkersIntoRange() throws {
        var timeline = Timeline()
        timeline.addMarker(TimelineMarker(name: "Before", time: 1))
        timeline.addMarker(TimelineMarker(name: "Inside", time: 4))
        timeline.addMarker(TimelineMarker(name: "After", time: 9))

        let trimmed = timeline.trimmed(to: TimeRange(start: 3, duration: 3))

        #expect(trimmed.markers.map(\.name) == ["Inside"])
        #expect(trimmed.markers.map(\.time) == [1])
    }

    @Test func addMarkerPromptParses() throws {
        let plan = try InterpretAgentCommandUseCase().execute(prompt: "add a marker")
        #expect(plan.commands == [.addMarker(name: "Marker")])
    }

    @Test func deleteMarkerPromptParsesIndex() throws {
        let plan = try InterpretAgentCommandUseCase().execute(prompt: "delete marker 2")
        #expect(plan.commands == [.deleteMarker(index: 2)])
    }
}

@Suite("Editor marker actions")
@MainActor
struct EditorMarkerActionTests {
    @Test func agentAddsAndDeletesMarkersAtPlayhead() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.seek(to: 1.5)

        #expect(await viewModel.perform(.addMarker(name: "Hook")) == .performed)
        #expect(viewModel.timeline.markers.count == 1)
        #expect(viewModel.timeline.markers.first?.name == "Hook")
        #expect(viewModel.timeline.markers.first?.time == 1.5)

        #expect(await viewModel.perform(.deleteMarker(index: 2)) == .skipped("There is no marker at position 2."))
        #expect(await viewModel.perform(.deleteMarker(index: 1)) == .performed)
        #expect(viewModel.timeline.markers.isEmpty)
        viewModel.tearDown()
    }
}
