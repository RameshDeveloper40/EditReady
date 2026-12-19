import Foundation
import Security

nonisolated final class KeychainGenerationConfigurationStore: GenerationConfigurationStore {
    private let keychainService: String
    private let apiKeyAccount: String
    private let defaults: UserDefaults
    private let modelIDDefaultsPrefix = "generation.model."
    private let endpointDefaultsKey = "generation.endpoint"
    private let serviceNameDefaultsKey = "generation.serviceName"

    init(
        keychainService: String = "com.editready.generation",
        apiKeyAccount: String = "generation-api-key",
        defaults: UserDefaults = .standard
    ) {
        self.keychainService = keychainService
        self.apiKeyAccount = apiKeyAccount
        self.defaults = defaults
    }

    func load() throws -> GenerationConfiguration {
        GenerationConfiguration(
            serviceName: defaults.string(forKey: serviceNameDefaultsKey),
            baseURL: defaults.string(forKey: endpointDefaultsKey),
            apiKey: try loadAPIKey(),
            modelIDs: Dictionary(
                uniqueKeysWithValues: GenerationCapability.allCases.compactMap { capability in
                    defaults.string(forKey: modelIDDefaultsKey(for: capability)).map { (capability, $0) }
                }
            )
        )
    }

    func saveAPIKey(_ apiKey: String?) throws {
        let trimmed = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        try deleteAPIKey()
        guard !trimmed.isEmpty else { return }
        var query = baseQuery()
        query[kSecValueData as String] = Data(trimmed.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    func saveEndpoint(_ endpointURL: String) throws {
        saveToDefaults(endpointURL, forKey: endpointDefaultsKey)
    }

    func saveServiceName(_ serviceName: String) throws {
        saveToDefaults(serviceName, forKey: serviceNameDefaultsKey)
    }

    func saveModelID(_ modelID: String, for capability: GenerationCapability) throws {
        saveToDefaults(modelID, forKey: modelIDDefaultsKey(for: capability))
    }

    private func saveToDefaults(_ value: String, forKey key: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(trimmed, forKey: key)
        }
    }

    private func loadAPIKey() throws -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data, let apiKey = String(data: data, encoding: .utf8) else {
                throw KeychainStoreError.invalidData
            }
            return apiKey
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    private func deleteAPIKey() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: apiKeyAccount
        ]
    }

    private func modelIDDefaultsKey(for capability: GenerationCapability) -> String {
        modelIDDefaultsPrefix + capability.rawValue
    }
}

nonisolated enum KeychainStoreError: LocalizedError, Equatable {
    case unexpectedStatus(OSStatus)
    case invalidData

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            return "Keychain error \(status)."
        case .invalidData:
            return "The stored API key could not be read."
        }
    }
}
