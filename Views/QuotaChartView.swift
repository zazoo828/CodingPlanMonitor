import SwiftUI

/// History chart; series come from SQLite snapshots via AppState.chartSeries.
public struct QuotaChartView: View {
    public struct Point: Identifiable, Equatable {
        public let id = UUID()
        public let capturedAt: Date
        public let remainingPercent: Double
        public init(capturedAt: Date, remainingPercent: Double) {
            self.capturedAt = capturedAt
            self.remainingPercent = remainingPercent
        }
    }

    public struct Series: Identifiable, Equatable {
        public let id: String
        public let name: String
        public let points: [Point]
        public init(id: String, name: String, points: [Point]) {
            self.id = id
            self.name = name
            self.points = points
        }
    }

    public let series: [Series]

    public init(series: [Series] = []) {
        self.series = series
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("历史剩余比例").font(.headline).foregroundStyle(QuotaTheme.textPrimary)
            if series.isEmpty || series.allSatisfy({ $0.points.isEmpty }) {
                Text("暂无历史快照 —— 刷新后将基于实际采集快照展示剩余比例曲线。")
                    .font(.callout)
                    .foregroundStyle(QuotaTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Canvas { context, size in
                    for (index, line) in series.enumerated() {
                        guard line.points.count > 1 else { continue }
                        var path = Path()
                        for (i, point) in line.points.enumerated() {
                            let x = size.width * CGFloat(i) / CGFloat(max(1, line.points.count - 1))
                            let y = size.height * (1 - CGFloat(point.remainingPercent / 100))
                            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                        }
                        context.stroke(path, with: .color(index == 0 ? QuotaTheme.blue : QuotaTheme.orange), lineWidth: 2)
                    }
                }
                .frame(height: 160)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(QuotaTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(QuotaTheme.border, lineWidth: 1))
    }
}
