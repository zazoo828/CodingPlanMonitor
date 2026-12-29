import Foundation
import Testing
@testable import CodingPlanMonitorCore

private func quotaStatus(_ status: QuotaStatus, remainingPercent: Double? = nil) -> ProviderQuota {
    ProviderQuota(
        providerID: "glm",
        dimensions: [
            QuotaDimension(id: "glm.five_hour", name: "5 小时窗口",
                           remainingPercent: remainingPercent)
        ],
        fetchedAt: Date(timeIntervalSince1970: 1),
        status: status,
        message: status == .unavailable ? "network timeout" : nil
    )
}

@Suite struct NotificationServiceTests {
    @Test func thresholdsMapToWarningCriticalAndExhausted() {
        var evaluator = QuotaNotificationEvaluator(thresholds: .init(warning: 20, critical: 10))
        let result = evaluator.evaluate(quotas: [
            "glm": quotaStatus(.normal, remainingPercent: 19),
            "critical": quotaStatus(.normal, remainingPercent: 9),
            "exhausted": quotaStatus(.normal, remainingPercent: 0),
        ])
        let categories = Set(result.map(\.category))
        #expect(categories.contains(.quotaLow))
        #expect(categories.contains(.quotaCritical))
        #expect(categories.contains(.quotaExhausted))
    }

    @Test func sameStateIsNotRepeatedAndRecoveryReentersAlertCycle() {
        var evaluator = QuotaNotificationEvaluator()
        let low = quotaStatus(.normal, remainingPercent: 15)
        #expect(evaluator.evaluate(quotas: ["glm": low]).count == 1)
        #expect(evaluator.evaluate(quotas: ["glm": low]).isEmpty)

        let recovered = quotaStatus(.normal, remainingPercent: 80)
        #expect(evaluator.evaluate(quotas: ["glm": recovered]).isEmpty)
        #expect(evaluator.evaluate(quotas: ["glm": low]).count == 1)
    }

    @Test func queryFailureHasSeparateCategoryAndDoesNotSpam() {
        var evaluator = QuotaNotificationEvaluator()
        let failed = quotaStatus(.unavailable)
        let first = evaluator.evaluate(quotas: ["glm": failed])
        #expect(first.count == 1)
        #expect(first.first?.category == .queryFailure)
        #expect(evaluator.evaluate(quotas: ["glm": failed]).isEmpty)
        #expect(evaluator.evaluate(quotas: ["glm": quotaStatus(.normal, remainingPercent: 80)]).isEmpty)
        #expect(evaluator.evaluate(quotas: ["glm": failed]).count == 1)
    }

    @Test func authenticationFailureIsDifferentFromQueryFailure() {
        var evaluator = QuotaNotificationEvaluator()
        #expect(evaluator.evaluate(quotas: ["glm": quotaStatus(.authenticationFailed)]).first?.category == .authenticationFailed)
        #expect(evaluator.evaluate(quotas: ["glm": quotaStatus(.unavailable)]).first?.category == .queryFailure)
    }

    @Test func thresholdsAreConfigurable() {
        var evaluator = QuotaNotificationEvaluator(thresholds: .init(warning: 50, critical: 25))
        #expect(evaluator.evaluate(quotas: ["glm": quotaStatus(.normal, remainingPercent: 30)]).first?.category == .quotaLow)
    }

    @Test func notificationServiceWithoutCenterStillReturnsEvaluatorAlerts() async {
        let service = NotificationService(center: nil)
        let alerts = await service.process(quotas: ["glm": quotaStatus(.normal, remainingPercent: 5)])
        #expect(alerts.first?.category == .quotaCritical)
        let again = await service.process(quotas: ["glm": quotaStatus(.normal, remainingPercent: 5)])
        #expect(again.isEmpty)
    }
}
