import Foundation

nonisolated struct GenerationApprovalRequest: Identifiable, Equatable, Sendable {
    let id: UUID
    let capability: GenerationCapability
    let prompt: String
    let providerName: String?

    init(
        id: UUID = UUID(),
        capability: GenerationCapability,
        prompt: String,
        providerName: String?
    ) {
        self.id = id
        self.capability = capability
        self.prompt = prompt
        self.providerName = providerName
    }
}

nonisolated struct GenerationApprovalPolicy: Equatable, Sendable {
    private(set) var autoAllowedCapabilities: Set<GenerationCapability>

    init(autoAllowedCapabilities: Set<GenerationCapability> = []) {
        self.autoAllowedCapabilities = autoAllowedCapabilities
    }

    func requiresApproval(for capability: GenerationCapability) -> Bool {
        !autoAllowedCapabilities.contains(capability)
    }

    func isAutoAllowed(_ capability: GenerationCapability) -> Bool {
        autoAllowedCapabilities.contains(capability)
    }

    mutating func setAutoAllowed(_ allowed: Bool, for capability: GenerationCapability) {
        if allowed {
            autoAllowedCapabilities.insert(capability)
        } else {
            autoAllowedCapabilities.remove(capability)
        }
    }
}

nonisolated protocol GenerationApprovalRepository: Sendable {
    func loadAutoAllowedCapabilities() async throws -> Set<GenerationCapability>
    func saveAutoAllowedCapabilities(_ capabilities: Set<GenerationCapability>) async throws
}
