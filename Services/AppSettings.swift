import Foundation
import Combine

/// Non-secret user settings. Credentials live in Keychain (Phase 4), never here.
public final class AppSettings: ObservableObject {
    @Published public var refreshIntervalSeconds: Double {
        didSet { defaults.set(refreshIntervalSeconds, forKey: Keys.refreshInterval) }
    }
    @Published public var lowThresholdPercent: Double {
        didSet { defaults.set(lowThresholdPercent, forKey: Keys.lowThreshold) }
    }
    @Published public var criticalThresholdPercent: Double {
        didSet { defaults.set(criticalThresholdPercent, forKey: Keys.criticalThreshold) }
    }

    private enum Keys {
        static let refreshInterval = "settings.refreshIntervalSeconds"
        static let lowThreshold = "settings.lowThresholdPercent"
        static let criticalThreshold = "settings.criticalThresholdPercent"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.refreshIntervalSeconds = defaults.object(forKey: Keys.refreshInterval) as? Double ?? 300
        self.lowThresholdPercent = defaults.object(forKey: Keys.lowThreshold) as? Double ?? 20
        self.criticalThresholdPercent = defaults.object(forKey: Keys.criticalThreshold) as? Double ?? 10
    }
}
