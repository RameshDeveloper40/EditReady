import Foundation

nonisolated struct GenerationProviderRegistry: Sendable {
    private let videoProviders: [String: any VideoGenerationProvider]
    private let imageProviders: [String: any ImageGenerationProvider]
    private let musicProviders: [String: any MusicGenerationProvider]
    private let speechProviders: [String: any SpeechGenerationProvider]

    init(
        videoProviders: [any VideoGenerationProvider] = [],
        imageProviders: [any ImageGenerationProvider] = [],
        musicProviders: [any MusicGenerationProvider] = [],
        speechProviders: [any SpeechGenerationProvider] = []
    ) {
        self.videoProviders = Self.index(videoProviders.map { ($0.providerName, $0) })
        self.imageProviders = Self.index(imageProviders.map { ($0.providerName, $0) })
        self.musicProviders = Self.index(musicProviders.map { ($0.providerName, $0) })
        self.speechProviders = Self.index(speechProviders.map { ($0.providerName, $0) })
    }

    private static func index<Provider>(_ providers: [(name: String, provider: Provider)]) -> [String: Provider] {
        var indexed: [String: Provider] = [:]
        for entry in providers where indexed[entry.name] == nil {
            indexed[entry.name] = entry.provider
        }
        return indexed
    }

    func hasProviders(for capability: GenerationCapability) -> Bool {
        !availableProviderNames(for: capability).isEmpty
    }

    func availableProviderNames(for capability: GenerationCapability) -> [String] {
        switch capability {
        case .video:
            return videoProviders.keys.sorted()
        case .image:
            return imageProviders.keys.sorted()
        case .music:
            return musicProviders.keys.sorted()
        case .speech:
            return speechProviders.keys.sorted()
        }
    }

    func videoProvider(named name: String? = nil) throws -> any VideoGenerationProvider {
        try Self.select(from: videoProviders, named: name, capability: .video)
    }

    func imageProvider(named name: String? = nil) throws -> any ImageGenerationProvider {
        try Self.select(from: imageProviders, named: name, capability: .image)
    }

    func musicProvider(named name: String? = nil) throws -> any MusicGenerationProvider {
        try Self.select(from: musicProviders, named: name, capability: .music)
    }

    func speechProvider(named name: String? = nil) throws -> any SpeechGenerationProvider {
        try Self.select(from: speechProviders, named: name, capability: .speech)
    }

    private static func select<Provider>(
        from providers: [String: Provider],
        named name: String?,
        capability: GenerationCapability
    ) throws -> Provider {
        if let name {
            guard let provider = providers[name] else {
                throw GenerationProviderError.unknownProvider(name: name, capability: capability)
            }
            return provider
        }
        guard let provider = providers.keys.sorted().first.flatMap({ providers[$0] }) else {
            throw GenerationProviderError.noProviderAvailable(capability)
        }
        return provider
    }
}
