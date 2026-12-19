import AVFoundation
import Foundation
import Speech

enum TranscriptionError: LocalizedError {
    case unavailable
    case unsupportedLocale
    case noAudioTrack

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "On-device speech transcription is not available on this Mac."
        case .unsupportedLocale:
            return "Speech transcription is not supported for your language yet."
        case .noAudioTrack:
            return "This media has no audio track to transcribe."
        }
    }
}

struct SpeechTranscriptionService: TranscriptionService {
    private let mediaLibrary: any MediaLibraryRepository

    init(mediaLibrary: any MediaLibraryRepository) {
        self.mediaLibrary = mediaLibrary
    }

    func transcribe(assetID: UUID) async throws -> [TranscriptWord] {
        guard SpeechTranscriber.isAvailable else { throw TranscriptionError.unavailable }
        let mediaURL = try await mediaLibrary.url(for: assetID)
        let didAccess = mediaURL.startAccessingSecurityScopedResource()
        defer { if didAccess { mediaURL.stopAccessingSecurityScopedResource() } }

        let audioURL = try await extractAudio(from: mediaURL)
        defer { try? FileManager.default.removeItem(at: audioURL) }

        let audioFile = try AVAudioFile(forReading: audioURL)
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) else {
            throw TranscriptionError.unsupportedLocale
        }
        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: [.audioTimeRange]
        )
        if let installationRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await installationRequest.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        guard let lastSample = try await analyzer.analyzeSequence(from: audioFile) else { return [] }
        try await analyzer.finalizeAndFinish(through: lastSample)

        var words: [TranscriptWord] = []
        for try await result in transcriber.results {
            words.append(contentsOf: TranscriptWordExtractor.words(from: result.text))
        }
        return words
    }

    private func extractAudio(from mediaURL: URL) async throws -> URL {
        let asset = AVURLAsset(url: mediaURL)
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else {
            throw TranscriptionError.noAudioTrack
        }
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw TranscriptionError.noAudioTrack
        }
        let audioURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")
        try await session.export(to: audioURL, as: .m4a)
        return audioURL
    }
}
