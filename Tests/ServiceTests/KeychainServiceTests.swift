import Foundation
import Testing
@testable import CodingPlanMonitorCore

private final class InMemoryCredentialStore: CredentialStore, @unchecked Sendable {
    var values: [String: String] = [:]
    func setSecret(_ secret: String, for account: String) throws { values[account] = secret }
    func secret(for account: String) throws -> String? { values[account] }
    func deleteSecret(for account: String) throws { values.removeValue(forKey: account) }
}

@Suite struct KeychainServiceTests {
    @Test func providerCredentialStoreUsesDedicatedAccounts() throws {
        let store = InMemoryCredentialStore()
        let credentials = ProviderCredentialStore(store: store)
        try credentials.setAPIKey("glm-secret", for: "glm")
        #expect(try credentials.apiKey(for: "glm") == "glm-secret")
        #expect(try credentials.apiKey(for: "minimax") == nil)
        #expect(store.values[CredentialAccount.apiKey(providerID: "glm")] == "glm-secret")
        try credentials.removeAPIKey(for: "glm")
        #expect(try credentials.apiKey(for: "glm") == nil)
    }

    @Test func realKeychainRoundTripWithTemporaryService() throws {
        let service = KeychainService(service: "com.codingplanmonitor.unittest.\(UUID().uuidString)")
        let account = "temporary.test.account"
        defer { try? service.deleteSecret(for: account) }
        try service.setSecret("secret-value", for: account)
        #expect(try service.secret(for: account) == "secret-value")
        try service.deleteSecret(for: account)
        #expect(try service.secret(for: account) == nil)
    }
}
