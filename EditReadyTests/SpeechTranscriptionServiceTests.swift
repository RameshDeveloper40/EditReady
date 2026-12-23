import AVFoundation
import Speech
import Testing
@testable import EditReady

@Suite("Speech transcription service")
@MainActor
struct SpeechTranscriptionServiceTests {
    @Test func unavailableSpeechEngineThrowsUnavailable() async throws {
        guard !SpeechTranscriber.isAvailable else { return }
        let audioURL = try TestMovieFactory.makeSilentAudio()
        defer { try? FileManager.default.removeItem(at: audioURL) }
        let service = SpeechTranscriptionService(mediaLibrary: PipelineMediaLibrary(mediaURL: audioURL))

        await #expect(throws: TranscriptionError.unavailable) {
            _ = try await service.transcribe(assetID: UUID())
        }
    }

    @Test func transcriptionErrorsExplainThemselves() {
        #expect(
            TranscriptionError.unavailable.errorDescription
                == "On-device speech transcription is not available on this Mac."
        )
        #expect(
            TranscriptionError.unsupportedLocale.errorDescription
                == "Speech transcription is not supported for your language yet."
        )
        #expect(
            TranscriptionError.noAudioTrack.errorDescription
                == "This media has no audio track to transcribe."
        )
    }
}
