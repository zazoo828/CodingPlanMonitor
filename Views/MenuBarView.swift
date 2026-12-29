import SwiftUI
import AppKit

/// Compact menu bar popup modelled after the dark "quota meter" reference:
/// one block per provider, one percent row + progress bar per quota window.
public struct MenuBarView: View {
    @ObservedObject private var state: AppState

    public init(state: AppState) {
        self.state = state
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Divider().overlay(QuotaTheme.border)

            VStack(alignment: .leading, spacing: 18) {
                ForEach(ProviderCatalog.all) { descriptor in
                    ProviderQuotaSection(
                        descriptor: descriptor,
                        quota: state.quotas[descriptor.id],
                        warningThreshold: state.settings.lowThresholdPercent,
                        criticalThreshold: state.settings.criticalThresholdPercent
                    )
                }
            }
            .padding(.vertical, 14)

            Text("以上数字为实际采集的额度快照，仅供参考。")
                .font(.system(size: 10))
                .foregroundStyle(QuotaTheme.textTertiary)

            Divider().overlay(QuotaTheme.border).padding(.top, 8)

            footer
        }
        .padding(16)
        .frame(width: 500)
        .background(QuotaTheme.background)
        .preferredColorScheme(.dark)
        .task { state.start() }
    }

    private var header: some View {
        HStack {
            Text("Coding Plan Monitor")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            Button {
                state.requestRefresh()
            } label: {
                Text(state.isRefreshing ? "刷新中…" : "自动刷新")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(QuotaTheme.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(QuotaTheme.green.opacity(0.15), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 10)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("上次刷新：\(QuotaFormat.timeOnly(state.lastRefreshAt))")
                Spacer()
                Text("刷新间隔：\(Int(state.settings.refreshIntervalSeconds / 60)) 分钟")
            }
            .font(.system(size: 11))
            .foregroundStyle(QuotaTheme.textSecondary)

            HStack(spacing: 16) {
                Button("手动刷新") { state.requestRefresh() }
                    .buttonStyle(.plain)
                Button("打开 Dashboard") {
                    FloatingPanelController.shared.showDashboard(state: state)
                }
                .buttonStyle(.plain)
                Button("设置") {
                    FloatingPanelController.shared.showSettings(state: state)
                }
                .buttonStyle(.plain)
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
            }
            .font(.system(size: 12))
            .foregroundStyle(QuotaTheme.blue)
        }
        .padding(.top, 10)
    }
}

private struct ProviderQuotaSection: View {
    let descriptor: ProviderDescriptor
    let quota: ProviderQuota?
    let warningThreshold: Double
    let criticalThreshold: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(QuotaFormat.menuTitle(descriptor))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                if let quota {
                    Text(QuotaFormat.statusLabel(quota.status))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(QuotaFormat.statusTint(quota.status))
                }
            }

            if let quota, quota.status.isSuccess {
                ForEach(quota.dimensions) { dimension in
                    QuotaBarRow(
                        dimension: dimension,
                        warningThreshold: warningThreshold,
                        criticalThreshold: criticalThreshold
                    )
                }
            } else {
                Text(quota?.message ?? "尚未获取额度")
                    .font(.system(size: 12))
                    .foregroundStyle(QuotaTheme.textSecondary)
            }
        }
    }
}

private struct QuotaBarRow: View {
    let dimension: QuotaDimension
    let warningThreshold: Double
    let criticalThreshold: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(Self.label(for: dimension))
                    .font(.system(size: 12))
                    .foregroundStyle(QuotaTheme.textPrimary)
                Spacer()
                Text(QuotaFormat.percent(dimension.remainingPercent, digits: 0))
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(QuotaTheme.border)
                    Capsule()
                        .fill(QuotaFormat.barTint(
                            remainingPercent: dimension.bestRemainingPercent,
                            warning: warningThreshold,
                            critical: criticalThreshold
                        ))
                        .frame(width: proxy.size.width * Self.fraction(dimension.remainingPercent))
                }
            }
            .frame(height: 6)
        }
    }

    private static func label(for dimension: QuotaDimension) -> String {
        switch dimension.kind {
        case .fiveHour: return "5 小时额度"
        case .weekly: return "周额度"
        default: return dimension.name
        }
    }

    private static func fraction(_ percent: Double?) -> CGFloat {
        CGFloat(max(0, min(1, (percent ?? 0) / 100)))
    }
}
