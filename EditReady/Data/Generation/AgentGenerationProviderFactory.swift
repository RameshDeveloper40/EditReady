import Foundation

nonisolated struct AgentGenerationProviderFactory: GenerationProviderFactory {
    private let httpClient: any HTTPDataClient
    private let downloadDirectory: URL
    private let pollInterval: Duration

    init(
        httpClient: any HTTPDataClient,
        downloadDirectory: URL,
        pollInterval: Duration = .seconds(2)
    ) {
        self.httpClient = httpClient
        self.downloadDirectory = downloadDirectory
        self.pollInterval = pollInterval
    }

    func makeRegistry(configuration: GenerationConfiguration) -> GenerationProviderRegistry {
        guard let endpointURL = configuration.endpointURL else {
            return GenerationProviderRegistry()
        }
        let serviceName = configuration.displayName
        let apiKey = configuration.trimmedAPIKey

        func provider(for capability: GenerationCapability) -> AgentGenerationProvider {
            AgentGenerationProvider(
                configuration: AgentProviderConfiguration(
                    serviceName: serviceName,
                    endpointURL: endpointURL,
                    apiKey: apiKey,
                    modelID: configuration.modelID(for: capability)
                ),
                httpClient: httpClient,
                downloadDirectory: downloadDirectory,
                pollInterval: pollInterval
            )
        }

        let capabilities = configuration.supportedCapabilities
        return GenerationProviderRegistry(
            videoProviders: capabilities.contains(.video) ? [provider(for: .video)] : [],
            imageProviders: capabilities.contains(.image) ? [provider(for: .image)] : [],
            musicProviders: capabilities.contains(.music) ? [provider(for: .music)] : [],
            speechProviders: capabilities.contains(.speech) ? [provider(for: .speech)] : []
        )
    }
}
