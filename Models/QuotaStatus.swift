import Foundation

/// Fetch result status for one provider.
public enum QuotaStatus: String, Codable, Sendable, Equatable {
    case normal
    case low
    case exhausted
    case authenticationFailed
    case unavailable

    /// Whether the status carries a usable quota snapshot.
    public var isSuccess: Bool {
        switch self {
        case .normal, .low, .exhausted:
            return true
        case .authenticationFailed, .unavailable:
            return false
        }
    }
}
