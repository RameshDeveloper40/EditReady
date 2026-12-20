import Foundation
import SwiftData

final class SwiftDataTranscriptRepository: TranscriptRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    @MainActor
    func loadTranscripts() async throws -> [UUID: [TranscriptWord]] {
        let descriptor = FetchDescriptor<TranscriptModel>()
        var transcripts: [UUID: [TranscriptWord]] = [:]
        for model in try modelContext.fetch(descriptor) {
            guard let words = try? JSONDecoder().decode([TranscriptWord].self, from: model.wordsData) else {
                continue
            }
            transcripts[model.assetID] = words
        }
        return transcripts
    }

    @MainActor
    func save(_ words: [TranscriptWord], for assetID: UUID) async throws {
        let wordsData = try JSONEncoder().encode(words)
        let descriptor = FetchDescriptor<TranscriptModel>(
            predicate: #Predicate { $0.assetID == assetID }
        )
        if let existing = try modelContext.fetch(descriptor).first {
            existing.wordsData = wordsData
        } else {
            modelContext.insert(TranscriptModel(assetID: assetID, wordsData: wordsData))
        }
        try modelContext.save()
    }

    @MainActor
    func deleteTranscript(for assetID: UUID) async throws {
        let descriptor = FetchDescriptor<TranscriptModel>(
            predicate: #Predicate { $0.assetID == assetID }
        )
        for model in try modelContext.fetch(descriptor) {
            modelContext.delete(model)
        }
        try modelContext.save()
    }
}
