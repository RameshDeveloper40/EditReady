import Foundation

nonisolated protocol VideoGenerationProvider: Sendable {
    var providerName: String { get }
    func generateVideo(_ request: VideoGenerationRequest) async throws -> GenerationArtifact
}

nonisolated protocol ImageGenerationProvider: Sendable {
    var providerName: String { get }
    func generateImage(_ request: ImageGenerationRequest) async throws -> GenerationArtifact
}

nonisolated protocol MusicGenerationProvider: Sendable {
    var providerName: String { get }
    func generateMusic(_ request: MusicGenerationRequest) async throws -> GenerationArtifact
}

nonisolated protocol SpeechGenerationProvider: Sendable {
    var providerName: String { get }
    func generateSpeech(_ request: SpeechGenerationRequest) async throws -> GenerationArtifact
}
