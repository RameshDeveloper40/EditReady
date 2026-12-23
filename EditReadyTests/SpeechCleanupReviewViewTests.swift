import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Speech cleanup review view")
@MainActor
struct SpeechCleanupReviewViewTests {
    private func item(
        _ kind: SpeechCleanupKind,
        start: Double,
        duration: Double,
        label: String
    ) -> SpeechCleanupItem {
        SpeechCleanupItem(
            kind: kind,
            range: TimeRange(start: start, duration: duration),
            label: label
        )
    }

    @Test func rendersPlanWithEveryKind() {
        let plan = SpeechCleanupPlan(items: [
            item(.filler, start: 1, duration: 0.4, label: "\"um\""),
            item(.pause, start: 3, duration: 1.2, label: "1.5s silence"),
            item(.retake, start: 6, duration: 2, label: "Retake: \"so today we\"")
        ])
        let viewModel = TestHarness().makeViewModel()

        ViewHost.render(SpeechCleanupReviewView(viewModel: viewModel, plan: plan))

        #expect(plan.items(of: .filler).count == 1)
        #expect(plan.items(of: .pause).count == 1)
        #expect(plan.items(of: .retake).count == 1)
        #expect(abs(plan.savedDuration - 3.6) < 0.001)
        viewModel.tearDown()
    }

    @Test func rendersEmptyPlan() {
        let viewModel = TestHarness().makeViewModel()

        ViewHost.render(SpeechCleanupReviewView(viewModel: viewModel, plan: SpeechCleanupPlan(items: [])))

        viewModel.tearDown()
    }

    @Test(arguments: SpeechCleanupKind.allCases)
    func rendersPlanWithSingleKind(kind: SpeechCleanupKind) {
        let plan = SpeechCleanupPlan(items: [
            item(kind, start: 0, duration: 1, label: kind.title)
        ])
        let viewModel = TestHarness().makeViewModel()

        ViewHost.render(SpeechCleanupReviewView(viewModel: viewModel, plan: plan))

        #expect(plan.items(of: kind).count == 1)
        #expect(plan.isEmpty == false)
        viewModel.tearDown()
    }

    @Test func rendersPlanWithMultipleItemsPerKind() {
        let plan = SpeechCleanupPlan(items: [
            item(.filler, start: 0, duration: 0.3, label: "\"um\""),
            item(.filler, start: 1, duration: 0.4, label: "\"uh\""),
            item(.pause, start: 2, duration: 1.0, label: "1.2s silence"),
            item(.pause, start: 4, duration: 0.8, label: "1.0s silence"),
            item(.retake, start: 6, duration: 2.5, label: "Retake: \"and then\""),
            item(.retake, start: 9, duration: 1.5, label: "Retake: \"we went\"")
        ])
        let viewModel = TestHarness().makeViewModel()

        ViewHost.render(SpeechCleanupReviewView(viewModel: viewModel, plan: plan))

        #expect(plan.items(of: .filler).count == 2)
        #expect(plan.items(of: .pause).count == 2)
        #expect(plan.items(of: .retake).count == 2)
        #expect(abs(plan.savedDuration - 6.5) < 0.001)
        viewModel.tearDown()
    }

    private func waitUntil(_ condition: () -> Bool) {
        for _ in 0..<40 {
            if condition() { return }
            ViewHost.drainRunLoop(seconds: 0.05)
        }
    }

    private func makeViewModelWithPlan(_ harness: TestHarness) async throws -> (EditorViewModel, SpeechCleanupPlan) {
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptionService.words = [
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 1, duration: 0.5)),
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 2, duration: 0.5)),
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 6, duration: 0.5))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)
        let plan = try #require(viewModel.prepareSpeechCleanup())
        return (viewModel, plan)
    }

    @Test func rendersPreparedPlanFromTranscript() async throws {
        let harness = TestHarness()
        let asset = MediaAsset(name: "Clip", duration: 10, kind: .video)
        harness.mediaLibrary.assets = [asset]
        harness.timelineRepository.timeline = Timeline(
            clips: [TimelineClip(assetID: asset.id, sourceRange: TimeRange(start: 0, duration: 10))]
        )
        harness.transcriptionService.words = [
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 1, duration: 0.5)),
            TranscriptWord(text: "hello", sourceRange: TimeRange(start: 2, duration: 0.5)),
            TranscriptWord(text: "um", sourceRange: TimeRange(start: 6, duration: 0.5))
        ]
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        await viewModel.transcribe(asset)

        let plan = try #require(viewModel.prepareSpeechCleanup())

        #expect(viewModel.pendingSpeechCleanupPlan == plan)
        #expect(!plan.items(of: .filler).isEmpty)
        ViewHost.render(SpeechCleanupReviewView(viewModel: viewModel, plan: plan))

        viewModel.cancelSpeechCleanup()
        #expect(viewModel.pendingSpeechCleanupPlan == nil)
        viewModel.tearDown()
    }
}
