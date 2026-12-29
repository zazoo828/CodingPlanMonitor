import Foundation
import Testing
@testable import CodingPlanMonitorCore

@Suite struct QuotaModelTests {
    @Test func quotaStatusRawValuesMatchThePublicContract() {
        #expect(QuotaStatus.normal.rawValue == "normal")
        #expect(QuotaStatus.low.rawValue == "low")
        #expect(QuotaStatus.exhausted.rawValue == "exhausted")
        #expect(QuotaStatus.authenticationFailed.rawValue == "authenticationFailed")
        #expect(QuotaStatus.unavailable.rawValue == "unavailable")
        #expect(QuotaStatus.normal.isSuccess)
        #expect(!QuotaStatus.authenticationFailed.isSuccess)
    }

    @Test func bestRemainingPercentOnlyDerivesFromProvidedValues() {
        let explicit = QuotaDimension(id: "a", name: "a", remainingPercent: 42)
        #expect(explicit.bestRemainingPercent == 42)

        let fromUsed = QuotaDimension(id: "b", name: "b", usedPercent: 26)
        #expect(fromUsed.bestRemainingPercent == 74)

        let fromAmounts = QuotaDimension(id: "c", name: "c", total: 100, remaining: 25)
        #expect(fromAmounts.bestRemainingPercent == 25)

        let unknown = QuotaDimension(id: "d", name: "d")
        #expect(unknown.bestRemainingPercent == nil)
    }

    @Test func providerQuotaCodableRoundTripKeepsAllOptionalFields() throws {
        let value = ProviderQuota(
            providerID: "glm",
            planName: "pro",
            dimensions: [
                QuotaDimension(
                    id: "glm.five_hour",
                    name: "5 小时窗口",
                    kind: .fiveHour,
                    unit: "credits",
                    total: 12000,
                    used: 273,
                    remaining: 11726,
                    remainingPercent: 98,
                    usedPercent: 2,
                    resetAt: Date(timeIntervalSince1970: 1_798_273_720),
                    expiresAt: nil
                ),
            ],
            fetchedAt: Date(timeIntervalSince1970: 1_798_259_529),
            status: .low,
            message: "detail",
            rawPayload: Data("{}".utf8)
        )

        let encoded = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(ProviderQuota.self, from: encoded)
        #expect(decoded == value)
    }

    @Test func replacingStatusKeepsOtherFieldsAndRawPayload() {
        let original = ProviderQuota(
            providerID: "glm",
            planName: "pro",
            dimensions: [QuotaDimension(id: "glm.five_hour", name: "5 小时窗口", remainingPercent: 5)],
            fetchedAt: Date(timeIntervalSince1970: 1),
            status: .normal,
            message: "m",
            rawPayload: Data("raw".utf8)
        )
        let replaced = original.replacingStatus(.low)
        #expect(replaced.status == .low)
        #expect(replaced.dimensions == original.dimensions)
        #expect(replaced.rawPayload == original.rawPayload)
        #expect(replaced.message == original.message)
    }
}
