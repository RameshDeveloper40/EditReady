import Foundation

nonisolated enum GenerationCapability: String, CaseIterable, Sendable {
    case video
    case image
    case music
    case speech
}

nonisolated struct VideoGenerationRequest: Equatable, Sendable {
    let prompt: String
    let duration: TimeInterval?

    init(prompt: String, duration: TimeInterval? = nil) {
        self.prompt = prompt
        self.duration = duration
    }
}

nonisolated struct ImageGenerationRequest: Equatable, Sendable {
    let prompt: String
    let width: Int
    let height: Int

    init(prompt: String, width: Int = 1024, height: Int = 1024) {
        self.prompt = prompt
        self.width = width
        self.height = height
    }
}

nonisolated struct MusicGenerationRequest: Equatable, Sendable {
    let prompt: String
    let duration: TimeInterval?

    init(prompt: String, duration: TimeInterval? = nil) {
        self.prompt = prompt
        self.duration = duration
    }
}

nonisolated struct SpeechGenerationRequest: Equatable, Sendable {
    let text: String
    let voiceIdentifier: String?

    init(text: String, voiceIdentifier: String? = nil) {
        self.text = text
        self.voiceIdentifier = voiceIdentifier
    }
}

nonisolated struct GenerationArtifact: Equatable, Sendable {
    let capability: GenerationCapability
    let fileURL: URL
}

nonisolated enum GenerationProviderError: LocalizedError, Equatable {
    case noProviderAvailable(GenerationCapability)
    case unknownProvider(name: String, capability: GenerationCapability)

    var errorDescription: String? {
        switch self {
        case .noProviderAvailable(let capability):
            return "No \(capability.rawValue) generation provider is configured."
        case .unknownProvider(let name, let capability):
            return "No \(capability.rawValue) generation provider named \(name) is configured."
        }
    }
}
