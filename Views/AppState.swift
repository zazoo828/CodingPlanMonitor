import Foundation
import SwiftUI
import AppKit
import Combine

/// Main-actor UI state. It only reads `QuotaManager` results; it never calls a provider directly.
@MainActor
public final class AppState: ObservableObject {
    @Published public private(set) var quotas: [String: ProviderQuota] = [:]
    @Published public private(set) var isRefreshing = false
    @Published public private(set) var lastRefreshAt: Date?
    @Published public private(set) var lastError: String?
    @Published public private(set) var history: [QuotaHistoryPoint] = []

    public let settings: AppSettings
    private let manager: QuotaManager
    private let repository: QuotaRepository?
    private let notifications: NotificationService?
    private var scheduler: RefreshScheduler?
    private var wakeCancellable: AnyCancellable?
    private var started = false

    public init(manager: QuotaManager,
                settings: AppSettings = AppSettings(),
                repository: QuotaRepository? = nil,
                notifications: NotificationService? = nil) {
        self.manager = manager
        self.settings = settings
        self.repository = repository
        self.notifications = notifications

        // Refresh after sleep/wake. The observer lives for the app's lifetime.
        self.wakeCancellable = NotificationCenter.default
            .publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in
                Task { @MainActor in await self?.refresh() }
            }
    }

    public convenience init(providers: [any QuotaProvider],
                            settings: AppSettings = AppSettings(),
                            repository: QuotaRepository? = nil,
                            notifications: NotificationService? = nil) {
        self.init(manager: QuotaManager(providers: providers), settings: settings,
                  repository: repository, notifications: notifications)
    }

    /// Build the live state. API keys come from macOS Keychain (env vars are a dev fallback).
    public static func live() -> AppState {
        let env = ProcessInfo.processInfo.environment
        let store = ProviderCredentialStore()
        var providers: [any QuotaProvider] = []
        if let key = key(for: "glm", store: store, envName: "GLM_API_KEY", env: env) {
            providers.append(GLMProvider(apiKey: key))
        }
        if let key = key(for: "minimax", store: store, envName: "MINIMAX_API_KEY", env: env) {
            providers.append(MiniMaxProvider(apiKey: key))
        }
        if let key = key(for: "stepfun", store: store, envName: "STEPFUN_API_KEY", env: env) {
            providers.append(StepProvider(apiKey: key))
        }
        let repository = try? QuotaRepository(database: QuotaDatabase(url: QuotaDatabase.defaultDatabaseURL()))
        return AppState(providers: providers, repository: repository, notifications: NotificationService.live())
    }

    private static func key(for providerID: String, store: ProviderCredentialStore,
                            envName: String, env: [String: String]) -> String? {
        let stored: String? = (try? store.apiKey(for: providerID)) ?? nil
        if let stored, !stored.isEmpty { return stored }
        if let value = env[envName], !value.isEmpty { return value }
        return nil
    }

    public func start() {
        guard !started else { return }
        started = true
        Task { _ = await notifications?.requestAuthorization() }
        restartScheduler()
    }

    public func stop() {
        started = false
        let current = scheduler
        scheduler = nil
        Task { await current?.stop() }
    }

    public func restartScheduler() {
        if let scheduler {
            Task { await scheduler.stop() }
        }
        let interval = max(1, settings.refreshIntervalSeconds)
        scheduler = RefreshScheduler(interval: interval) { [weak self] in
            await self?.refresh()
        }
        Task { await scheduler?.start() }
    }

    /// Manual refresh and wake refresh both call this method.
    public func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        lastError = nil
        let result = await manager.refreshAll()
        quotas = result
        lastRefreshAt = await manager.lastRefresh()
        if let repository {
            _ = try? repository.recordAll(Array(result.values))
            history = (try? repository.history(limit: 1000)) ?? []
        }
        if let notifications {
            let thresholds = QuotaNotificationThresholds(warning: settings.lowThresholdPercent,
                                                         critical: settings.criticalThresholdPercent)
            _ = await notifications.process(quotas: result, thresholds: thresholds)
        }
        isRefreshing = false
    }

    public var chartSeries: [QuotaChartView.Series] {
        let grouped = Dictionary(grouping: history) { "\($0.providerID)|\($0.dimensionID)" }
        return grouped.keys.sorted().compactMap { key in
            guard let points = grouped[key], let first = points.first else { return nil }
            return QuotaChartView.Series(
                id: key,
                name: "\(QuotaFormat.menuTitle(ProviderCatalog.descriptor(for: first.providerID))) · \(first.name)",
                points: points.map { QuotaChartView.Point(capturedAt: $0.capturedAt, remainingPercent: $0.remainingPercent ?? 0) }
            )
        }
    }

    public func requestRefresh() {
        Task { await refresh() }
    }
}
