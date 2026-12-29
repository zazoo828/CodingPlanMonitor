import Foundation
import Testing
import AppKit
@testable import CodingPlanMonitorCore

private actor LifecycleCounter {
    private var count = 0
    func increment() -> Int { count += 1; return count }
    func value() -> Int { count }
}

private struct LifecycleProvider: QuotaProvider {
    let id: String = "glm"
    let displayName: String = "GLM"
    let counter: LifecycleCounter

    func fetchQuota() async throws -> ProviderQuota {
        _ = await counter.increment()
        return ProviderQuota(
            providerID: "glm",
            dimensions: [QuotaDimension(id: "glm.five_hour", name: "5 小时窗口", remainingPercent: 80)],
            fetchedAt: Date(timeIntervalSince1970: 1),
            status: .normal
        )
    }
}

@MainActor
private func waitUntil(timeout: TimeInterval = 2,
                       _ condition: @escaping () async -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if await condition() { return true }
        try? await Task.sleep(nanoseconds: 10_000_000)
    }
    return await condition()
}

@Suite struct AppLifecycleTests {
    @Test @MainActor func startTriggersImmediateRefresh() async {
        let counter = LifecycleCounter()
        let state = AppState(providers: [LifecycleProvider(counter: counter)])
        state.start()
        let ok = await waitUntil { state.quotas["glm"] != nil }
        #expect(ok)
        #expect(await counter.value() >= 1)
        state.stop()
    }

    @Test @MainActor func wakeNotificationTriggersRefresh() async {
        let counter = LifecycleCounter()
        let state = AppState(providers: [LifecycleProvider(counter: counter)])
        await state.refresh()
        let before = await counter.value()
        NotificationCenter.default.post(name: NSWorkspace.didWakeNotification, object: nil)
        let got = await waitUntil { await counter.value() > before }
        #expect(got)
        state.stop()
    }

    @Test @MainActor func manualRefreshUpdatesTimestamp() async {
        let counter = LifecycleCounter()
        let state = AppState(providers: [LifecycleProvider(counter: counter)])
        await state.refresh()
        #expect(state.lastRefreshAt != nil)
        #expect(state.isRefreshing == false)
        state.stop()
    }
}
