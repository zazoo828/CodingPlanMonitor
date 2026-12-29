# Phase 5 / 最终验收核对

| 验收项 | 状态 | 证据 |
|---|---|---|
| 不依赖 DSH / Claude Code / Codex | ✅ | 无这些依赖；干净 Swift Package（系统 SwiftUI/SQLite/Security/UserNotifications） |
| GLM 额度查询准确 | ✅ | Phase 1 live probe + `GLMProviderTests` fixture |
| Step 额度查询准确 | ✅ | Phase 1 live probe + `StepProviderTests` fixture |
| MiniMax 额度查询准确 | ✅ | Phase 1 live probe + `MiniMaxProviderTests` fixture |
| 三家数据独立刷新 | ✅ | `QuotaManager.refreshAll` TaskGroup；`QuotaManagerTests.refreshAllIsolatesProviderFailure` |
| 自动刷新间隔可配置 | ✅ | `AppSettings.refreshIntervalSeconds` + `SettingsView` + `RefreshScheduler` |
| 可以手动刷新 | ✅ | `AppState.requestRefresh()` + `MenuBarView`「手动刷新」+ `AppLifecycleTests` |
| 展示实际额度重置时间 | ✅ | GLM nextResetTime / MiniMax end_time / StepFun expires_at 映射 |
| 查询失败不会伪装成 0% | ✅ | 失败 status → `unavailable/authenticationFailed`，无数字、`—` |
| 支持 macOS 通知 | ✅ | `NotificationService` + evaluator 单测（阈值/去重/恢复） |
| Token 安全存储 | ✅ | `KeychainService` + real Keychain roundtrip 测试 |
| 支持历史数据 | ✅ | `QuotaDatabase` SQLite + `QuotaRepository` + `QuotaChartView(series:)` |
| 可以独立运行 | ✅ | `swift build`、`./.build/debug/CodingPlanMonitor` 启动 smoke |
| 可以通过 .app 安装和启动 | ✅ | `dist/CodingPlanMonitor.app`，ad-hoc signed，zip 可分发 |

测试：51 tests / 12 suites passed。构建：`./scripts/build_app.sh` 成功。
