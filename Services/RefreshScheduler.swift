import Foundation

/// Runs the refresh action immediately on start, then every `interval` seconds.
///
/// Manual refresh and wake-from-sleep use the same `refreshNow()` entry point.
public actor RefreshScheduler {
    public typealias Action = @Sendable () async -> Void

    private let interval: TimeInterval
    private let action: Action
    private var loopTask: Task<Void, Never>?

    public init(interval: TimeInterval = 300, action: @escaping Action) {
        self.interval = max(1, interval)
        self.action = action
    }

    public func start() {
        guard loopTask == nil else { return }
        let interval = self.interval
        let action = self.action
        loopTask = Task {
            await action()
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                } catch {
                    break
                }
                if Task.isCancelled { break }
                await action()
            }
        }
    }

    public func stop() {
        loopTask?.cancel()
        loopTask = nil
    }

    public func isRunning() -> Bool {
        loopTask != nil
    }

    /// Manual refresh / wake-from-sleep path.
    public func refreshNow() async {
        await action()
    }
}
