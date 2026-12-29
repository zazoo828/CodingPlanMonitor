import Foundation
import Testing
@testable import CodingPlanMonitorCore

@Suite struct QuotaFormatTests {
    @Test func statusLabelsMatchTheMenuBarVocabulary() {
        #expect(QuotaFormat.statusLabel(.normal) == "正常")
        #expect(QuotaFormat.statusLabel(.low) == "额度不足")
        #expect(QuotaFormat.statusLabel(.exhausted) == "额度耗尽")
        #expect(QuotaFormat.statusLabel(.authenticationFailed) == "登录失效")
        #expect(QuotaFormat.statusLabel(.unavailable) == "查询失败")
    }

    @Test func remainingSummaryIncludesAmountsAndPercentForGlmLikeDimension() {
        let quota = ProviderQuota(
            providerID: "glm",
            dimensions: [
                QuotaDimension(id: "glm.five_hour", name: "5 小时窗口",
                               total: 12000, remaining: 11678, remainingPercent: 97.3)
            ],
            status: .normal
        )
        let text = QuotaFormat.remainingSummary(quota)
        #expect(text.contains("11,678"))
        #expect(text.contains("12,000"))
        #expect(text.contains("97.3%"))
    }

    @Test func remainingSummaryShowsOnlyPercentWhenNoAbsoluteCounts() {
        let quota = ProviderQuota(
            providerID: "minimax",
            dimensions: [
                QuotaDimension(id: "minimax.weekly", name: "周窗口", remainingPercent: 74)
            ],
            status: .normal
        )
        #expect(QuotaFormat.remainingSummary(quota).contains("74.0%"))
    }

    @Test func providerCatalogHasTheThreePhaseOneProviders() {
        #expect(ProviderCatalog.all.map(\.id) == ["glm", "stepfun", "minimax"])
    }

    @Test func menuTitlesAndAccentsMatchTheReferenceDesign() {
        let glm = ProviderCatalog.descriptor(for: "glm")
        let step = ProviderCatalog.descriptor(for: "stepfun")
        let minimax = ProviderCatalog.descriptor(for: "minimax")
        #expect(QuotaFormat.menuTitle(glm) == "GLM Coding Plan")
        #expect(QuotaFormat.menuTitle(step) == "Step Coding Plan")
        #expect(QuotaFormat.menuTitle(minimax) == "MiniMax Coding Plan")
        #expect(QuotaFormat.accent(step) != QuotaFormat.accent(glm))
    }
}
