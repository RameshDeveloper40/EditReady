import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Title inspector view")
@MainActor
struct TitleInspectorViewTests {
    @Test func rendersEmptyStateWithoutSelectedTitle() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.render(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.selectedTitle == nil)
        #expect(viewModel.timeline.titles.isEmpty)
        viewModel.tearDown()
    }

    @Test(arguments: MotionGraphicsStyle.allCases)
    func rendersEditorForSelectedTitle(style: MotionGraphicsStyle) async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: style)

        ViewHost.render(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.selectedTitle?.style == style)
        #expect(viewModel.selectedTitleID == viewModel.timeline.titles.first?.id)
        viewModel.tearDown()
    }

    @Test func rendersEmptyStateWhenTitleExistsButIsNotSelected() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .dataCard)
        viewModel.selectedTitleID = nil

        ViewHost.render(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.timeline.titles.count == 1)
        #expect(viewModel.selectedTitle == nil)
        viewModel.tearDown()
    }

    @Test func rendersEditedTitleInPreview() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .lowerThird)
        var edited = try #require(viewModel.selectedTitle)
        edited.headline = "Ada Lovelace"
        edited.subheadline = "Mathematician"
        edited.accentColor = RGBAColor(red: 1, green: 0, blue: 0)
        edited.textColor = .ink
        edited.duration = 5

        await viewModel.applyTitleEdits(edited)

        ViewHost.render(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.selectedTitle?.headline == "Ada Lovelace")
        #expect(viewModel.selectedTitle?.subheadline == "Mathematician")
        #expect(viewModel.selectedTitle?.duration == 5)
        viewModel.tearDown()
    }

    @Test func hostsEditorInWindowAndLoadsDraftFromSelectedTitle() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.addTitle(style: .lowerThird)

        ViewHost.hostInWindow(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.selectedTitle != nil)
        viewModel.tearDown()
    }

    @Test func hostsEmptyStateInWindow() async {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()

        ViewHost.hostInWindow(TitleInspectorView(editorViewModel: viewModel))

        #expect(viewModel.selectedTitle == nil)
        viewModel.tearDown()
    }

}
