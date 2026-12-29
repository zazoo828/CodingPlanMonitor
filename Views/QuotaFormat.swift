import Foundation
import SwiftUI

public struct ProviderDescriptor: Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let symbolName: String

    public init(id: String, displayName: String, symbolName: String) {
        self.id = id
        self.displayName = displayName
        self.symbolName = symbolName
    }
}

public enum ProviderCatalog {
    public static let all: [ProviderDescriptor] = [
        ProviderDescriptor(id: "glm", displayName: "智谱 GLM Coding Plan", symbolName: "sparkles"),
        ProviderDescriptor(id: "stepfun", displayName: "StepFun Step Plan", symbolName: "arrow.up.right.circle"),
        ProviderDescriptor(id: "minimax", displayName: "MiniMax M Plan", symbolName: "square.stack.3d.up"),
    ]

    public static func descriptor(for id: String) -> ProviderDescriptor {
        all.first(where: { $0.id == id }) ?? ProviderDescriptor(id: id, displayName: id, symbolName: "questionmark.circle")
    }
}

/// Shared presentation helpers. Views never fetch anything themselves.
public enum QuotaFormat {
    public static func menuTitle(_ descriptor: ProviderDescriptor) -> String {
        switch descriptor.id {
        case "glm": return "GLM Coding Plan"
        case "stepfun": return "Step Coding Plan"
        case "minimax": return "MiniMax Coding Plan"
        default: return descriptor.displayName
        }
    }

    /// Progress bar tint for a remaining quota percentage. Thresholds are
    /// inclusive: reaching the warning threshold turns orange, reaching the
    /// critical threshold turns red.
    public static func barTint(remainingPercent: Double?, warning: Double, critical: Double) -> Color {
        guard let remainingPercent else { return QuotaTheme.textTertiary }
        if remainingPercent <= critical { return QuotaTheme.red }
        if remainingPercent <= warning { return QuotaTheme.orange }
        return QuotaTheme.green
    }

    public static func statusLabel(_ status: QuotaStatus) -> String {
        switch status {
        case .normal: return "正常"
        case .low: return "额度不足"
        case .exhausted: return "额度耗尽"
        case .authenticationFailed: return "登录失效"
        case .unavailable: return "查询失败"
        }
    }

    public static func statusTint(_ status: QuotaStatus) -> Color {
        switch status {
        case .normal: return QuotaTheme.green
        case .low: return QuotaTheme.orange
        case .exhausted: return .red
        case .authenticationFailed: return .pink
        case .unavailable: return .gray
        }
    }

    public static func number(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = value.rounded() == value ? 0 : 2
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    public static func percent(_ value: Double?, digits: Int = 1) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(format: "%.\(digits)f%%", value)
    }

    public static func dateTime(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }

    public static func timeOnly(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    /// One-line summary used in the menu bar popup.
    public static func remainingSummary(_ quota: ProviderQuota) -> String {
        guard quota.status.isSuccess, !quota.dimensions.isEmpty else { return "—" }
        return quota.dimensions.map { dimension in
            let shortName = dimension.name.replacingOccurrences(of: " ", with: "")
            if let remaining = dimension.remaining, let total = dimension.total {
                return "\(shortName) \(number(remaining))/\(number(total)) (\(percent(dimension.remainingPercent)))"
            }
            if let remainingPercent = dimension.remainingPercent {
                return "\(shortName) 剩余 \(Self.percent(remainingPercent))"
            }
            return dimension.name
        }.joined(separator: " · ")
    }
}
