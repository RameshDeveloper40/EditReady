import Foundation
import Testing
@testable import EditReady

@Suite("Built-in media library")
struct MediaLibraryTests {
    @Test func catalogItemsHaveUniqueIDsAndAudioKind() {
        let ids = MediaLibraryCatalog.items.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(MediaLibraryCatalog.items.allSatisfy { $0.kind == .audio })
        #expect(!MediaLibraryCatalog.items.isEmpty)
    }

    @Test func generatedAudioIsDeterministicWAV() throws {
        let item = try #require(MediaLibraryCatalog.item(id: "calm-pad"))
        let first = GenerateLibraryAudioUseCase().execute(item: item)
        let second = GenerateLibraryAudioUseCase().execute(item: item)

        #expect(first == second)
        #expect(String(decoding: first.prefix(4), as: UTF8.self) == "RIFF")
        #expect(String(decoding: first[8..<12], as: UTF8.self) == "WAVE")
        let expectedBytes = 44 + Int(item.durationSeconds) * GenerateLibraryAudioUseCase.sampleRate * 2
        #expect(first.count == expectedBytes)
    }

    @Test func everyCatalogItemRendersNonEmptyAudio() {
        for item in MediaLibraryCatalog.items {
            let data = GenerateLibraryAudioUseCase().execute(item: item)
            #expect(data.count > 44)
        }
    }
}

@Suite("Editor library actions")
@MainActor
struct EditorLibraryActionTests {
    @Test func insertingLibraryItemPlacesAudioAtPlayhead() async throws {
        let harness = TestHarness()
        let viewModel = harness.makeViewModel()
        await viewModel.load()
        let item = try #require(MediaLibraryCatalog.item(id: "calm-pad"))

        let outcome = await viewModel.insertLibraryItem(item)

        #expect(outcome == .performed)
        #expect(viewModel.assets.contains { $0.name.localizedCaseInsensitiveContains(item.title) })
        #expect(viewModel.timeline.audioTracks[0].count == 1)
        viewModel.tearDown()
    }
}
