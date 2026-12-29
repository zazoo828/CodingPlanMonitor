import Foundation
import Security

public enum KeychainError: Error, Equatable {
    case unexpectedStatus(OSStatus)
    case encodingFailed
}

public protocol CredentialStore: Sendable {
    func setSecret(_ secret: String, for account: String) throws
    func secret(for account: String) throws -> String?
    func deleteSecret(for account: String) throws
}

/// macOS Keychain wrapper for provider API keys. Nothing is written to logs or config files.
public final class KeychainService: CredentialStore, @unchecked Sendable {
    public let service: String

    public init(service: String = "com.codingplanmonitor.credentials") {
        self.service = service
    }

    public func setSecret(_ secret: String, for account: String) throws {
        var query = baseQuery(account: account)
        let attributes: [String: Any] = [kSecValueData as String: Data(secret.utf8)]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            query[kSecValueData as String] = Data(secret.utf8)
            query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(query as CFDictionary, nil)
            if addStatus != errSecSuccess { throw KeychainError.unexpectedStatus(addStatus) }
        } else if updateStatus != errSecSuccess {
            throw KeychainError.unexpectedStatus(updateStatus)
        }
    }

    public func secret(for account: String) throws -> String? {
        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
        guard let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw KeychainError.encodingFailed
        }
        return value
    }

    public func deleteSecret(for account: String) throws {
        let status = SecItemDelete(baseQuery(account: account) as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}

/// Account naming shared by all callers (never store a token in UserDefaults).
public enum CredentialAccount {
    public static func apiKey(providerID: String) -> String { "provider.\(providerID).apiKey" }
}

public struct ProviderCredentialStore: Sendable {
    private let store: any CredentialStore

    public init(store: any CredentialStore = KeychainService()) {
        self.store = store
    }

    public func setAPIKey(_ key: String, for providerID: String) throws {
        try store.setSecret(key, for: CredentialAccount.apiKey(providerID: providerID))
    }

    public func apiKey(for providerID: String) throws -> String? {
        try store.secret(for: CredentialAccount.apiKey(providerID: providerID))
    }

    public func removeAPIKey(for providerID: String) throws {
        try store.deleteSecret(for: CredentialAccount.apiKey(providerID: providerID))
    }
}
