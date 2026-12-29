import Foundation

/// Coordinates all provider fetches.
///
/// - Providers run concurrently and a failure in one never blocks the others.
/// - Only transient failures are retried (at most one retry by default).
/// - Derived `low` / `exhausted` states come from the remaining percentage.
public actor QuotaManager {
    private let providers: [any QuotaProvider]
    private let lowThreshold: Double
    private let maxRetries: Int
    private let retryDelayNanoseconds: UInt64
    private let now: @Sendable () -> Date

    private var latest: [String: ProviderQuota] = [:]
    private var lastRefreshAt: Date?
    private var refreshInFlight = false

    public init(
        providers: [any QuotaProvider],
        lowThreshold: Double = 20,
        maxRetries: Int = 1,
        retryDelayNanoseconds: UInt64 = 500_000_000,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.providers = providers
        self.lowThreshold = lowThreshold
        self.maxRetries = maxRetries
        self.retryDelayNanoseconds = retryDelayNanoseconds
        self.now = now
    }

    public func snapshot() -> [String: ProviderQuota] {
        latest
    }

    public func lastRefresh() -> Date? {
        lastRefreshAt
    }

    /// Refresh every provider concurrently. Never throws.
    @discardableResult
    public func refreshAll() async -> [String: ProviderQuota] {
        if refreshInFlight { return latest }
        refreshInFlight = true
        defer { refreshInFlight = false }

        let providers = self.providers
        let results = await withTaskGroup(of: ProviderQuota.self) { group in
            for provider in providers {
                group.addTask { await self.fetchWithRetry(provider) }
            }
            var out: [String: ProviderQuota] = [:]
            for await quota in group {
                out[quota.providerID] = quota
            }
            return out
        }

        for (id, quota) in results {
            latest[id] = quota
        }
        lastRefreshAt = now()
        return latest
    }

    private func fetchWithRetry(_ provider: any QuotaProvider) async -> ProviderQuota {
        var attempts = 0
        while true {
            do {
                let quota = try await provider.fetchQuota()
                return classify(quota)
            } catch let error as ProviderError {
                if error.isRetryable && attempts < maxRetries {
                    attempts += 1
                    if retryDelayNanoseconds > 0 {
                        try? await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    }
                    continue
                }
                return failureQuota(providerID: provider.id, error: error)
            } catch {
                return failureQuota(
                    providerID: provider.id,
                    error: ProviderError.unavailable(error.localizedDescription)
                )
            }
        }
    }

    private func classify(_ quota: ProviderQuota) -> ProviderQuota {
        guard quota.status == .normal else { return quota }
        let values = quota.dimensions.compactMap { $0.bestRemainingPercent }
        guard let minimum = values.min() else { return quota }
        if minimum <= 0 { return quota.replacingStatus(.exhausted) }
        if minimum <= lowThreshold { return quota.replacingStatus(.low) }
        return quota
    }

    private func failureQuota(providerID: String, error: ProviderError) -> ProviderQuota {
        ProviderQuota(
            providerID: providerID,
            planName: nil,
            dimensions: [],
            fetchedAt: now(),
            status: error.status,
            message: error.message,
            rawPayload: nil
        )
    }
}
