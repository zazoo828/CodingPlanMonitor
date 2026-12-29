import Foundation

/// High-level facade over QuotaDatabase: write snapshots, read history.
public final class QuotaRepository: @unchecked Sendable {
    public let database: QuotaDatabase

    public init(database: QuotaDatabase) {
        self.database = database
    }

    @discardableResult
    public func record(_ quota: ProviderQuota) throws -> Int64 {
        try database.insert(snapshot: quota)
    }

    @discardableResult
    public func recordAll(_ quotas: [ProviderQuota]) throws -> [Int64] {
        var ids: [Int64] = []
        for quota in quotas {
            ids.append(try database.insert(snapshot: quota))
        }
        return ids
    }

    public func history(providerID: String? = nil,
                        dimensionID: String? = nil,
                        limit: Int = 1000) throws -> [QuotaHistoryPoint] {
        try database.history(providerID: providerID, dimensionID: dimensionID, limit: limit)
    }

    public func snapshotCount() throws -> Int {
        try database.snapshotCount()
    }
}
