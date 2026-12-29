import Foundation
import Testing
@testable import CodingPlanMonitorCore

private struct LoopProvider: QuotaProvider {
    let id: String
    let displayName: String
    let counter: LoopCounter
    func fetchQuota() async throws -> ProviderQuota {
        await counter.increment()
        return ProviderQuota(
            providerID: id,
            dimensions: [QuotaDimension(id: "\(id).five_hour", name: "5 小时窗口", remainingPercent: 80)],
            fetchedAt: Date(timeIntervalSince1970: 1),
            status: .normal
        )
    }
}

private actor LoopCounter {
    private var count = 0
    func increment() { count += 1 }
    func value() -> Int { count }
}

@Suite struct LongRunningTests {
    @Test func repeatedRefreshLoopKeepsConsistentState() async {
        let counter = LoopCounter()
        let manager = QuotaManager(providers: [LoopProvider(id: "glm", displayName: "GLM", counter: counter)],
                                   maxRetries: 0)
        for _ in 0..<200 {
            let snapshot = await manager.refreshAll()
            #expect(snapshot["glm"]?.status == .normal)
        }
        #expect(await counter.value() == 200)
        #expect(await manager.snapshot().count == 1)
    }

    @Test func repeatedEvaluatorDoesNotRepeatNotification() {
        var evaluator = QuotaNotificationEvaluator()
        let quota = ProviderQuota(
            providerID: "glm",
            dimensions: [QuotaDimension(id: "glm.five_hour", name: "5 小时窗口", remainingPercent: 5)],
            fetchedAt: Date(timeIntervalSince1970: 1),
            status: .normal
        )
        var alertCount = 0
        for _ in 0..<1000 {
            alertCount += evaluator.evaluate(quotas: ["glm": quota]).count
        }
        #expect(alertCount == 1)
    }
}
