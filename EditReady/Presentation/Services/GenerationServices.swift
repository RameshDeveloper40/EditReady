import Foundation

nonisolated protocol GenerationProviderFactory {
    func makeRegistry(configuration: GenerationConfiguration) -> GenerationProviderRegistry
}
