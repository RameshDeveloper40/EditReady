import Foundation

struct UserDefaultsGenerationApprovalRepository: GenerationApprovalRepository {
    private static let key = "generation.autoAllowedCapabilities"

    nonisolated(unsafe) private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadAutoAllowedCapabilities() async throws -> Set<GenerationCapability> {
        let rawValues = defaults.stringArray(forKey: Self.key) ?? []
        return Set(rawValues.compactMap(GenerationCapability.init(rawValue:)))
    }

    func saveAutoAllowedCapabilities(_ capabilities: Set<GenerationCapability>) async throws {
        defaults.set(capabilities.map(\.rawValue).sorted(), forKey: Self.key)
    }
}
