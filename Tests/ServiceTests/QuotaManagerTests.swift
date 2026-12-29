import Foundation
import Testing
@testable import CodingPlanMonitorCore

private struct StubProvider: QuotaProvider {
    let id: String
    let displayName: String
    let handler: @Sendable () async throws -> ProviderQuota

    func fetchQuota() async throws -> ProviderQuota {
        try await handler()
    }
}

private actor AttemptCounter {
    private var count = 0

    func increment() -> Int {
        count += 1
        return count
    }

    func value() -> Int { count }
}

private func makeQuota(_ id: String, remainingPercent: Double = 50) -> ProviderQuota {
    ProviderQuota(
        providerID: id,
        planName: "plan",
        dimensions: [
            QuotaDimension(id: "\(id).five_hour", name: "5 小时窗口",
                           kind: .fiveHour, remainingPercent: remainingPercent),
        ],
        fetchedAt: Date(timeIntervalSince1970: 1_798_259_529),
        status: .normal
    )
}

@Suite struct QuotaManagerTests {
    @Test func refreshAllIsolatesProviderFailure() async {
        let fixed = Date(timeIntervalSince1970: 1_798_259_529)
        let a = StubProvider(id: "a", displayName: "A") { makeQuota("a") }
        let b = StubProvider(id: "b", displayName: "B") { throw ProviderError.authenticationFailed("bad") }
        let c = StubProvider(id: "c", displayName: "C") { makeQuota("c") }

        let manager = QuotaManager(providers: [a, b, c],
                                   maxRetries: 0,
                                   retryDelayNanoseconds: 0,
                                   now: { fixed })
        let out = await manager.refreshAll()

        #expect(out.count == 3)
        #expect(out["a"]?.status == .normal)
        #expect(out["b"]?.status == .authenticationFailed)
        #expect(out["c"]?.status == .normal)
        #expect(await manager.snapshot().count == 3)
        #expect(await manager.lastRefresh() == fixed)
    }

    @Test func retryableErrorIsRetriedOnceThenSucceeds() async {
        let counter = AttemptCounter()
        let provider = StubProvider(id: "a", displayName: "A") {
            let n = await counter.increment()
            if n == 1 {
                throw ProviderError.unavailable("timeout", kind: .timeout, isRetryable: true)
            }
            return makeQuota("a")
        }
        let manager = QuotaManager(providers: [provider], maxRetries: 1, retryDelayNanoseconds: 0)
        let out = await manager.refreshAll()

        #expect(await counter.value() == 2)
        #expect(out["a"]?.status == .normal)
    }

    @Test func authenticationFailureIsNotRetried() async {
        let counter = AttemptCounter()
        let provider = StubProvider(id: "a", displayName: "A") {
            _ = await counter.increment()
            throw ProviderError.authenticationFailed("bad")
        }
        let manager = QuotaManager(providers: [provider], maxRetries: 1, retryDelayNanoseconds: 0)
        _ = await manager.refreshAll()

        #expect(await counter.value() == 1)
    }

    @Test func remainingPercentDrivesLowAndExhaustedStatus() async {
        let low = StubProvider(id: "low", displayName: "L") { makeQuota("low", remainingPercent: 15) }
        let exhausted = StubProvider(id: "ex", displayName: "E") { makeQuota("ex", remainingPercent: 0) }
        let ok = StubProvider(id: "ok", displayName: "O") { makeQuota("ok", remainingPercent: 50) }
        let manager = QuotaManager(providers: [low, exhausted, ok], maxRetries: 0)
        let out = await manager.refreshAll()

        #expect(out["low"]?.status == .low)
        #expect(out["ex"]?.status == .exhausted)
        #expect(out["ok"]?.status == .normal)
    }
}
