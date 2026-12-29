import Foundation
import UserNotifications

public struct QuotaNotificationThresholds: Sendable, Equatable {
    public var warning: Double
    public var critical: Double

    public init(warning: Double = 20, critical: Double = 10) {
        self.warning = warning
        self.critical = critical
    }
}

public enum QuotaNotificationCategory: String, Sendable, Equatable {
    case quotaLow
    case quotaCritical
    case quotaExhausted
    case queryFailure
    case authenticationFailed
}

public struct QuotaNotification: Equatable, Sendable {
    public let providerID: String
    public let dimensionID: String?
    public let category: QuotaNotificationCategory
    public let title: String
    public let body: String

    public init(providerID: String, dimensionID: String?, category: QuotaNotificationCategory,
                title: String, body: String) {
        self.providerID = providerID
        self.dimensionID = dimensionID
        self.category = category
        self.title = title
        self.body = body
    }
}

/// Pure alert state machine: no UserNotifications dependency, easy to unit test.
///
/// - Same alert state is not repeated on every refresh (dedup by state key).
/// - Recovery clears the key, so entering the alert again can notify again.
/// - Query failure / auth failure use a separate state key and category.
public struct QuotaNotificationEvaluator: Sendable {
    private var lastState: [String: QuotaNotificationCategory] = [:]
    private let thresholds: QuotaNotificationThresholds

    public init(thresholds: QuotaNotificationThresholds = QuotaNotificationThresholds()) {
        self.thresholds = thresholds
    }

    public mutating func evaluate(quotas: [String: ProviderQuota]) -> [QuotaNotification] {
        var notifications: [QuotaNotification] = []
        for providerID in quotas.keys.sorted() {
            guard let quota = quotas[providerID] else { continue }

            if quota.status == .authenticationFailed || quota.status == .unavailable {
                let failureKey = "\(providerID)|failure"
                let category: QuotaNotificationCategory =
                    quota.status == .authenticationFailed ? .authenticationFailed : .queryFailure
                if lastState[failureKey] != category {
                    lastState[failureKey] = category
                    notifications.append(QuotaNotification(
                        providerID: providerID,
                        dimensionID: nil,
                        category: category,
                        title: quota.status == .authenticationFailed ? "登录失效：\(providerID)" : "查询失败：\(providerID)",
                        body: quota.message ?? (quota.status == .authenticationFailed ? "请重新填写 API Key。" : "请稍后重试。")
                    ))
                }
                continue
            }

            guard quota.status.isSuccess else { continue }
            lastState.removeValue(forKey: "\(providerID)|failure")

            var activeKeys = Set<String>()
            for dimension in quota.dimensions {
                let key = "\(providerID)|\(dimension.id)"
                activeKeys.insert(key)
                let remaining = dimension.bestRemainingPercent
                let category: QuotaNotificationCategory?
                if let remaining {
                    if remaining <= 0 {
                        category = .quotaExhausted
                    } else if remaining < thresholds.critical {
                        category = .quotaCritical
                    } else if remaining < thresholds.warning {
                        category = .quotaLow
                    } else {
                        category = nil
                    }
                } else {
                    category = nil
                }

                if let category {
                    if lastState[key] != category {
                        lastState[key] = category
                        notifications.append(QuotaNotification(
                            providerID: providerID,
                            dimensionID: dimension.id,
                            category: category,
                            title: Self.title(category, providerID: providerID),
                            body: "\(dimension.name) 剩余 \(QuotaFormat.percent(remaining))（阈值 \(Int(thresholds.warning))% / \(Int(thresholds.critical))%）"
                        ))
                    }
                } else {
                    lastState.removeValue(forKey: key)  // recovered -> allow re-entry
                }
            }
            for key in Array(lastState.keys) where key.hasPrefix("\(providerID)|") && !activeKeys.contains(key) {
                lastState.removeValue(forKey: key)
            }
        }
        return notifications
    }

    private static func title(_ category: QuotaNotificationCategory, providerID: String) -> String {
        switch category {
        case .quotaLow: return "额度不足：\(providerID)"
        case .quotaCritical: return "严重警告：\(providerID)"
        case .quotaExhausted: return "额度耗尽：\(providerID)"
        case .queryFailure: return "查询失败：\(providerID)"
        case .authenticationFailed: return "登录失效：\(providerID)"
        }
    }
}

/// Posts UNUserNotificationCenter notifications for evaluator results.
public actor NotificationService {
    private var evaluator: QuotaNotificationEvaluator
    private let center: UNUserNotificationCenter?

    public init(center: UNUserNotificationCenter? = nil,
                thresholds: QuotaNotificationThresholds = QuotaNotificationThresholds()) {
        self.center = center
        self.evaluator = QuotaNotificationEvaluator(thresholds: thresholds)
    }

    public static func live() -> NotificationService {
        // UNUserNotificationCenter.current() throws an NSException when the process has no
        // app bundle identity (e.g. a bare SwiftPM executable). A real .app bundle has one.
        let center: UNUserNotificationCenter? = Bundle.main.bundleIdentifier == nil
            ? nil
            : UNUserNotificationCenter.current()
        return NotificationService(center: center)
    }

    public func requestAuthorization() async -> Bool {
        guard let center else { return false }
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    @discardableResult
    public func process(quotas: [String: ProviderQuota],
                        thresholds: QuotaNotificationThresholds? = nil) async -> [QuotaNotification] {
        if let thresholds { evaluator = QuotaNotificationEvaluator(thresholds: thresholds) }
        let alerts = evaluator.evaluate(quotas: quotas)
        for alert in alerts { await post(alert) }
        return alerts
    }

    private func post(_ alert: QuotaNotification) async {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.userInfo = ["category": alert.category.rawValue, "providerID": alert.providerID]
        let request = UNNotificationRequest(identifier: "cpm-\(alert.category.rawValue)-\(alert.providerID)-\(alert.dimensionID ?? "all")",
                                            content: content, trigger: nil)
        try? await center.add(request)
    }
}
