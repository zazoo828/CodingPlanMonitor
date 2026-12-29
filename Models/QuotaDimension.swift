import Foundation

/// Stable semantic kind of a quota window.
public enum QuotaDimensionKind: String, Codable, Sendable, Equatable {
    case fiveHour = "five_hour"
    case weekly
    case monthly
    case other
}

/// One quota dimension of a provider plan (for example: 5-hour window, weekly window).
public struct QuotaDimension: Codable, Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let kind: QuotaDimensionKind?
    public let unit: String?
    public let total: Double?
    public let used: Double?
    public let remaining: Double?
    public let remainingPercent: Double?
    public let usedPercent: Double?
    public let resetAt: Date?
    public let expiresAt: Date?

    public init(
        id: String,
        name: String,
        kind: QuotaDimensionKind? = nil,
        unit: String? = nil,
        total: Double? = nil,
        used: Double? = nil,
        remaining: Double? = nil,
        remainingPercent: Double? = nil,
        usedPercent: Double? = nil,
        resetAt: Date? = nil,
        expiresAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.unit = unit
        self.total = total
        self.used = used
        self.remaining = remaining
        self.remainingPercent = remainingPercent
        self.usedPercent = usedPercent
        self.resetAt = resetAt
        self.expiresAt = expiresAt
    }

    /// Remaining percentage, computed only from values the provider gave us.
    /// Never invents a number: nil when the source has no percentage or total.
    public var bestRemainingPercent: Double? {
        if let remainingPercent { return remainingPercent }
        if let usedPercent { return max(0, min(100, 100 - usedPercent)) }
        if let remaining, let total, total > 0 { return remaining / total * 100 }
        return nil
    }
}
