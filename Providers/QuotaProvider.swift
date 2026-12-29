import Foundation

/// A provider adapter only fetches and maps one provider's quota data.
public protocol QuotaProvider: Sendable {
    var id: String { get }
    var displayName: String { get }

    func fetchQuota() async throws -> ProviderQuota
}

/// Errors produced by a provider adapter. `status` is what the UI should display.
public struct ProviderError: Error, Equatable, Sendable {
    public enum Kind: String, Sendable, Equatable {
        case timeout
        case network
        case httpStatus
        case rateLimited
        case unauthorized
        case invalidResponse
        case businessError
    }

    public let kind: Kind
    public let status: QuotaStatus
    public let message: String
    public let isRetryable: Bool

    public init(kind: Kind, status: QuotaStatus, message: String, isRetryable: Bool = false) {
        self.kind = kind
        self.status = status
        self.message = message
        self.isRetryable = isRetryable
    }

    public static func authenticationFailed(_ message: String) -> ProviderError {
        ProviderError(kind: .unauthorized, status: .authenticationFailed, message: message)
    }

    public static func unavailable(_ message: String,
                                   kind: Kind = .invalidResponse,
                                   isRetryable: Bool = false) -> ProviderError {
        ProviderError(kind: kind, status: .unavailable, message: message, isRetryable: isRetryable)
    }
}
