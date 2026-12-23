import Foundation
import SwiftData
import Testing
@testable import EditReady

@Suite("SwiftData transcript repository")
@MainActor
struct SwiftDataTranscriptRepositoryTests {
    private func makeRepository() throws -> (repository: SwiftDataTranscriptRepository, container: ModelContainer) {
        let container = try ModelContainer(
            for: TranscriptModel.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return (SwiftDataTranscriptRepository(modelContext: container.mainContext), container)
    }

    private func makeWords(_ texts: [String]) -> [TranscriptWord] {
        texts.enumerated().map { index, text in
            TranscriptWord(
                text: text,
                sourceRange: TimeRange(start: Double(index), duration: 0.5),
                speaker: index.isMultiple(of: 2) ? "A" : nil
            )
        }
    }

    @Test func freshStoreLoadsNoTranscripts() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        #expect(try await repository.loadTranscripts().isEmpty)
    }

    @Test func saveAndLoadRoundTripPreservesWords() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }
        let assetID = UUID()
        let words = makeWords(["hello", "world"])

        try await repository.save(words, for: assetID)

        #expect(try await repository.loadTranscripts() == [assetID: words])
    }

    @Test func savingTheSameAssetUpdatesInsteadOfDuplicating() async throws {
        let (repository, container) = try makeRepository()
        let assetID = UUID()

        try await repository.save(makeWords(["one"]), for: assetID)
        let updatedWords = makeWords(["two", "three"])
        try await repository.save(updatedWords, for: assetID)

        #expect(try await repository.loadTranscripts() == [assetID: updatedWords])
        #expect(try container.mainContext.fetch(FetchDescriptor<TranscriptModel>()).count == 1)
    }

    @Test func separateAssetsKeepSeparateTranscripts() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }
        let first = UUID()
        let second = UUID()
        let firstWords = makeWords(["a"])
        let secondWords = makeWords(["b"])

        try await repository.save(firstWords, for: first)
        try await repository.save(secondWords, for: second)

        let loaded = try await repository.loadTranscripts()
        #expect(loaded.count == 2)
        #expect(loaded[first] == firstWords)
        #expect(loaded[second] == secondWords)
    }

    @Test func corruptStoredDataIsSkipped() async throws {
        let (repository, container) = try makeRepository()
        let good = UUID()
        let keptWords = makeWords(["kept"])
        try await repository.save(keptWords, for: good)
        container.mainContext.insert(
            TranscriptModel(assetID: UUID(), wordsData: Data("not json".utf8))
        )

        let loaded = try await repository.loadTranscripts()

        #expect(loaded == [good: keptWords])
    }

    @Test func deleteRemovesOnlyThatAsset() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }
        let first = UUID()
        let second = UUID()
        try await repository.save(makeWords(["a"]), for: first)
        try await repository.save(makeWords(["b"]), for: second)

        try await repository.deleteTranscript(for: first)

        #expect(try await repository.loadTranscripts().keys.sorted(by: { $0.uuidString < $1.uuidString })
            == [second].sorted(by: { $0.uuidString < $1.uuidString }))
    }

    @Test func deletingAMissingTranscriptIsANoOp() async throws {
        let (repository, container) = try makeRepository()
        defer { withExtendedLifetime(container) {} }

        try await repository.deleteTranscript(for: UUID())

        #expect(try await repository.loadTranscripts().isEmpty)
    }
}
