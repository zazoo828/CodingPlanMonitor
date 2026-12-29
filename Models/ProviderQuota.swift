import Foundation

/// Unified quota snapshot for one provider.
public struct ProviderQuota: Codable, Sendable, Equatable {
    public let providerID: String
    public let planName: String?
    public let dimensions: [QuotaDimension]
    public let fetchedAt: Date
    public let status: QuotaStatus
    /// Human-readable detail for failures or extra context (never contains a token).
    public let message: String?
    /// Original response body, retained for diagnosing API changes.
    public let rawPayload: Data?

    public init(
        providerID: String,
        planName: String? = nil,
        dimensions: [QuotaDimension] = [],
        fetchedAt: Date = Date(),
        status: QuotaStatus,
        message: String? = nil,
        rawPayload: Data? = nil
    ) {
        self.providerID = providerID
        self.planName = planName
        self.dimensions = dimensions
        self.fetchedAt = fetchedAt
        self.status = status
        self.message = message
        self.rawPayload = rawPayload
    }

    public func replacingStatus(_ status: QuotaStatus) -> ProviderQuota {
        ProviderQuota(
            providerID: providerID,
            planName: planName,
            dimensions: dimensions,
            fetchedAt: fetchedAt,
            status: status,
            message: message,
            rawPayload: rawPayload
        )
    }

    public var rawText: String? {
        rawPayload.flatMap { String(data: $0, encoding: .utf8) }
    }
}
