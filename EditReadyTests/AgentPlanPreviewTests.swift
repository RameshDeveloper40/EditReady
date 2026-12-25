import Foundation
import Testing
@testable import EditReady

@Suite("Agent plan preview mapping")
struct AgentPlanPreviewTests {
    @Test func setClipSpeed_affects_selected_clip() {
        let selectedID = UUID()
        let clips: [TimelineClip] = [
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2))
        ]
        let plan = AgentPlan(
            commands: [.setClipSpeed(value: 1.5)],
            summary: "Set clip speed to 1.5x"
        )
        let affected = plan.affectedClipIDs(selectedClipID: selectedID, clips: clips)
        #expect(affected == [selectedID])
    }

    @Test func selectClip_index_affects_specified_clip() {
        let clips: [TimelineClip] = [
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2))
        ]
        let plan = AgentPlan(
            commands: [.selectClip(index: 1)],
            summary: "Select clip 1"
        )
        let affected = plan.affectedClipIDs(selectedClipID: nil, clips: clips)
        #expect(affected == [clips[0].id])
    }

    @Test func selectClip_out_of_range_no_affect() {
        let clips: [TimelineClip] = [
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let plan = AgentPlan(
            commands: [.selectClip(index: 5)],
            summary: "Select clip 5 (out of range)"
        )
        let affected = plan.affectedClipIDs(selectedClipID: nil, clips: clips)
        #expect(affected.isEmpty)
    }

    @Test func inspection_only_commands_no_affect() {
        let selectedID = UUID()
        let clips: [TimelineClip] = [
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1))
        ]
        let plan = AgentPlan(
            commands: [.inspectTimeline],
            summary: "Inspect the timeline"
        )
        let affected = plan.affectedClipIDs(selectedClipID: selectedID, clips: clips)
        #expect(affected.isEmpty)
    }

    @Test func multiple_commands_union() {
        let selectedID = UUID()
        let clips: [TimelineClip] = [
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 0, duration: 1)),
            TimelineClip(assetID: UUID(), sourceRange: TimeRange(start: 1, duration: 2))
        ]
        let plan = AgentPlan(
            commands: [.setClipSpeed(value: 1.5), .selectClip(index: 2)],
            summary: "Set speed then select clip 2"
        )
        let affected = plan.affectedClipIDs(selectedClipID: selectedID, clips: clips)
        #expect(affected.count == 2)  // selected clip + clip at index 2, both distinct
    }
}
