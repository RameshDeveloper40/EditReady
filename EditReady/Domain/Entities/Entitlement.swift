import Foundation

nonisolated protocol EntitlementProviding: Sendable {
    func canUseGenerationFeatures() async -> Bool
}

/// Local-first policy. Local editing is always free. Generation uses
/// providers the user configured with their own keys, so it stays enabled
/// without an account. A future account-backed service can replace this
/// without touching callers.
nonisolated struct LocalEntitlementService: EntitlementProviding {
    init() {}

    func canUseGenerationFeatures() async -> Bool { true }
}
