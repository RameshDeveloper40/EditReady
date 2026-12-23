import Foundation
import Testing
@testable import EditReady

@Suite("Generation types")
struct GenerationTypesTests {
    @Test func capabilitiesCoverEveryCase() {
        #expect(GenerationCapability.allCases == [.video, .image, .music, .speech])
        #expect(GenerationCapability.video.rawValue == "video")
        #expect(GenerationCapability.speech.rawValue == "speech")
    }

    @Test func requestInitializersApplyTheirDefaults() {
        let video = VideoGenerationRequest(prompt: "waves")
        #expect(video.duration == nil)

        let image = ImageGenerationRequest(prompt: "poster")
        #expect(image.width == 1024)
        #expect(image.height == 1024)

        let music = MusicGenerationRequest(prompt: "theme")
        #expect(music.duration == nil)

        let speech = SpeechGenerationRequest(text: "hello")
        #expect(speech.voiceIdentifier == nil)
    }

    @Test func requestInitializersKeepExplicitValues() {
        #expect(VideoGenerationRequest(prompt: "a", duration: 4).duration == 4)
        #expect(ImageGenerationRequest(prompt: "b", width: 512, height: 256) == ImageGenerationRequest(prompt: "b", width: 512, height: 256))
        #expect(MusicGenerationRequest(prompt: "c", duration: 9).duration == 9)
        #expect(SpeechGenerationRequest(text: "d", voiceIdentifier: "voice").voiceIdentifier == "voice")
    }

    @Test func errorDescriptionsNameCapabilityAndProvider() {
        #expect(
            GenerationProviderError.noProviderAvailable(.video).errorDescription
                == "No video generation provider is configured."
        )
        #expect(
            GenerationProviderError.unknownProvider(name: "sora", capability: .image).errorDescription
                == "No image generation provider named sora is configured."
        )
    }
}
