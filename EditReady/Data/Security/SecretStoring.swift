import Foundation

nonisolated protocol SecretStoring {
    func read() throws -> String?
    func save(_ secret: String?) throws
    func delete() throws
}

nonisolated enum SecretStoreError: LocalizedError, Equatable {
    case invalidData

    var errorDescription: String? {
        "The stored secret could not be read."
    }
}
