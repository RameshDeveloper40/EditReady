import Foundation
import Testing
@testable import EditReady

@Suite("Secret store errors")
struct SecretStoreErrorTests {
    @Test func invalidDataExplainsTheFailure() {
        #expect(
            SecretStoreError.invalidData.errorDescription
                == "The stored secret could not be read."
        )
    }

    @Test func readingCorruptedSecretThrowsInvalidData() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = FileSecretStore(account: "corrupted", directory: directory)
        try store.save("valid secret")
        let storedFile = try #require(
            FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first
        )
        try Data([0xFF, 0xFE, 0x00]).write(to: storedFile)

        #expect(throws: SecretStoreError.self) {
            try store.read()
        }
    }
}
