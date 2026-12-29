import SwiftUI

public struct DashboardView: View {
    @ObservedObject private var state: AppState

    public init(state: AppState) {
        self.state = state
    }

    public var body: some View {
        ScrollView {
            DashboardContent(state: state)
        }
        .background(QuotaTheme.background)
        .frame(minWidth: 1000, minHeight: 700)
        .preferredColorScheme(.dark)
        .task { state.start() }
    }
}

/// Inner dashboard layout, separated so it can be rendered without a ScrollView in previews.
public struct DashboardContent: View {
    @ObservedObject private var state: AppState

    public init(state: AppState) {
        self.state = state
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Coding Plan Monitor")
                        .font(.largeTitle.bold())
                        .foregroundStyle(QuotaTheme.textPrimary)
                    Text("最近更新：\(QuotaFormat.dateTime(state.lastRefreshAt))")
                        .font(.subheadline)
                        .foregroundStyle(QuotaTheme.textSecondary)
                }
                Spacer()
                if state.isRefreshing {
                    ProgressView().controlSize(.small).tint(QuotaTheme.green)
                }
                Button {
                    state.requestRefresh()
                } label: {
                    Text("刷新全部")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(QuotaTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(QuotaTheme.surface, in: Capsule())
                        .overlay(Capsule().stroke(QuotaTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(state.isRefreshing)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: 16, alignment: .top)], spacing: 16) {
                ForEach(ProviderCatalog.all) { descriptor in
                    ProviderCardView(descriptor: descriptor, quota: state.quotas[descriptor.id])
                }
            }

            QuotaChartView(series: state.chartSeries)
        }
        .padding(24)
    }
}
