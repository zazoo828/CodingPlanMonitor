import SwiftUI

/// One provider card on the Dashboard.
public struct ProviderCardView: View {
    let descriptor: ProviderDescriptor
    let quota: ProviderQuota?

    public init(descriptor: ProviderDescriptor, quota: ProviderQuota?) {
        self.descriptor = descriptor
        self.quota = quota
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(QuotaFormat.menuTitle(descriptor), systemImage: descriptor.symbolName)
                    .font(.headline)
                    .foregroundStyle(QuotaTheme.textPrimary)
                Spacer()
                StatusBadge(status: quota?.status ?? .unavailable)
            }

            HStack(spacing: 16) {
                field("Provider", descriptor.displayName)
                field("Plan", quota?.planName ?? "—")
                Spacer()
            }

            Divider().overlay(QuotaTheme.border)

            if let quota, quota.status.isSuccess {
                ForEach(quota.dimensions) { dimension in
                    DimensionBlock(dimension: dimension)
                }
            } else {
                Text(quota?.message ?? "尚无数据，请点击刷新")
                    .font(.callout)
                    .foregroundStyle(QuotaTheme.textSecondary)
            }

            Divider().overlay(QuotaTheme.border)

            HStack {
                Text("Last Updated").font(.caption).foregroundStyle(QuotaTheme.textSecondary)
                Spacer()
                Text(QuotaFormat.dateTime(quota?.fetchedAt))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(QuotaTheme.textPrimary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(QuotaTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12).stroke(QuotaTheme.border, lineWidth: 1)
        )
    }

    private func field(_ name: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(name).font(.caption).foregroundStyle(QuotaTheme.textSecondary)
            Text(value).font(.callout.weight(.medium)).lineLimit(1).foregroundStyle(QuotaTheme.textPrimary)
        }
    }
}

private struct StatusBadge: View {
    let status: QuotaStatus

    var body: some View {
        Text(QuotaFormat.statusLabel(status))
            .font(.caption.weight(.semibold))
            .foregroundStyle(QuotaFormat.statusTint(status))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(QuotaFormat.statusTint(status).opacity(0.12), in: Capsule())
    }
}

private struct DimensionBlock: View {
    let dimension: QuotaDimension

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(dimension.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(QuotaTheme.textPrimary)
                Spacer()
                Text("Usage \(QuotaFormat.percent(dimension.usedPercent))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(QuotaTheme.textSecondary)
            }

            HStack(alignment: .top, spacing: 18) {
                metric("Remaining", QuotaFormat.number(dimension.remaining))
                metric("Used", QuotaFormat.number(dimension.used))
                metric("Total", QuotaFormat.number(dimension.total))
                metric("Reset Time", resetText)
            }

            Text("剩余比例 \(QuotaFormat.percent(dimension.remainingPercent))")
                .font(.caption)
                .foregroundStyle(QuotaTheme.textSecondary)

            if let expiresAt = dimension.expiresAt {
                Text("到期 \(QuotaFormat.dateTime(expiresAt))")
                    .font(.caption)
                    .foregroundStyle(QuotaTheme.textSecondary)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(QuotaTheme.elevated))
    }

    private var resetText: String {
        if let resetAt = dimension.resetAt { return QuotaFormat.dateTime(resetAt) }
        return dimension.expiresAt == nil ? "—" : "—（无重置）"
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(QuotaTheme.textSecondary)
            Text(value)
                .font(.callout.monospacedDigit())
                .foregroundStyle(QuotaTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
