import Foundation
import Testing
@testable import CodingPlanMonitorCore

private actor SchedulerCounter {
    private var count = 0
    func increment() { count += 1 }
    func value() -> Int { count }
}

@Suite struct RefreshSchedulerTests {
    @Test func refreshNowInvokesAction() async {
        let counter = SchedulerCounter()
        let scheduler = RefreshScheduler(interval: 300) { await counter.increment() }
        await scheduler.refreshNow()
        #expect(await counter.value() == 1)
    }

    @Test func startFiresImmediatelyAndThenRepeats() async {
        let counter = SchedulerCounter()
        let scheduler = RefreshScheduler(interval: 0.05) { await counter.increment() }
        await scheduler.start()

        for _ in 0..<100 {
            if await counter.value() >= 2 { break }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        await scheduler.stop()

        #expect(await counter.value() >= 2)
    }
}
