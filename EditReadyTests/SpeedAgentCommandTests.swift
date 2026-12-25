import Foundation
import Testing
@testable import EditReady

@Suite("Clip speed agent commands")
struct SpeedAgentCommandParserTests {
    @Test func speedPromptParsesMultiplier() throws {
        let plan = try InterpretAgentCommandUseCase().execute(prompt: "set speed to 1.5")
        #expect(plan.commands == [.setClipSpeed(value: 1.5)])
    }

    @Test func freezePromptParsesFreezeAndUnfreeze() throws {
        let freezePlan = try InterpretAgentCommandUseCase().execute(prompt: "freeze frame")
        #expect(freezePlan.commands == [.setClipFreezeFrame(frozen: true)])

        let unfreezePlan = try InterpretAgentCommandUseCase().execute(prompt: "unfreeze the frame")
        #expect(unfreezePlan.commands == [.setClipFreezeFrame(frozen: false)])
    }

    @Test func modelPlanParsesSpeedAndFreeze() throws {
        let plan = try ParseModelAgentPlanUseCase().execute(
            #"{"commands":[{"type":"setClipSpeed","value":2},{"type":"setClipFreezeFrame","frozen":true}]}"#
        )
        #expect(plan.commands == [.setClipSpeed(value: 2), .setClipFreezeFrame(frozen: true)])
    }
}

@Suite("Editor speed agent actions")
@MainActor
struct EditorSpeedActionTests {
    @Test func speedAndFreezeApplyToSelectedClip() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)

        #expect(await viewModel.perform(.setClipSpeed(value: 2)) == .performed)
        #expect(viewModel.timeline.clips[0].speed == 2)

        #expect(await viewModel.perform(.setClipFreezeFrame(frozen: true)) == .performed)
        #expect(viewModel.timeline.clips[0].freezeFrameTime == viewModel.timeline.clips[0].sourceRange.start)

        #expect(await viewModel.perform(.setClipFreezeFrame(frozen: false)) == .performed)
        #expect(viewModel.timeline.clips[0].freezeFrameTime == nil)
        viewModel.tearDown()
    }

    @Test func speedRequiresSelectionAndPositiveValue() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        #expect(await viewModel.perform(.setClipSpeed(value: 2)) == .skipped("Select a clip first."))

        await viewModel.addAssetToTimeline(MediaAsset(name: "Main", duration: 4, kind: .video))
        viewModel.selectClip(id: viewModel.timeline.clips[0].id)
        #expect(await viewModel.perform(.setClipSpeed(value: 0)) == .skipped("Speed must be greater than zero."))
        viewModel.tearDown()
    }
}
