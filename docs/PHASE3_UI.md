# Phase 3 — macOS UI

日期：2026-12-26

## 已实现

| 文件 | 内容 |
|---|---|
| `App/CodingPlanMonitorApp.swift` | `@main` SwiftUI App：`MenuBarExtra` 菜单栏 + `Window(id: "dashboard")` + `Settings` scene |
| `App/AppDelegate.swift` | `NSApplicationDelegate`：`.accessory` 激活策略（只在菜单栏、不进 Dock） |
| `Views/MenuBarView.swift` | 菜单栏弹出面板（深色 quota meter 风格）：每家一个 block，每个窗口一行「5 小时额度 / 周额度 + 百分比 + 进度条」；正常 / 额度不足 / 登录失效 / 查询失败状态；底部刷新时间、刷新间隔、手动刷新、Dashboard、设置、退出 |
| `Views/DashboardView.swift` | 完整独立 Dashboard：标题 + 更新时间 + 刷新全部 + 三家卡片网格 + 历史图占位 |
| `Views/ProviderCardView.swift` | 供应商卡片：Provider / Plan / Remaining / Used / Total / Usage / Reset Time / Last Updated / Status；按 `dimensions` 动态展示（不同家窗口结构不同） |
| `Views/QuotaChartView.swift` | `历史剩余比例` 图表占位（Phase 4 接 SQLite 快照后填数据） |
| `Views/SettingsView.swift` | 设置：自动刷新间隔（1/5/15/30/60 分钟）、告警阈值（20% / 10% 可调） |
| `Views/AppState.swift` | `@MainActor ObservableObject`；只读 `QuotaManager` 的发布状态；`RefreshScheduler` + 休眠唤醒通知（`NSWorkspace.didWakeNotification`）触发刷新 |
| `Views/QuotaFormat.swift` | ProviderCatalog、状态文案/颜色、数字/百分比/日期格式化、菜单栏 summary |
| `Views/QuotaTheme.swift` | 统一深色 quota-meter 调色板（background / surface / border / text / green / blue）—— menubar、Dashboard、Settings 共用 |
| `Services/AppSettings.swift` | 非秘密配置（UserDefaults）：刷新间隔、阈值 |

## 交互约定

- 菜单栏概览不是只有百分比：`QuotaStatus` → 正常 / 额度不足 / 额度耗尽 / 登录失效 / 查询失败。
- 查询失败时显示 `message` / “—”，**不显示 0%**。
- 卡片字段来自 `ProviderQuota.dimensions`，没有的字段显示 “—”；GLM=2 维、MiniMax=2 维、StepFun=1 维（monthly credit）。
- `View` 不请求任何供应商接口，只读 `AppState.quotas`。
- 视觉：菜单栏、Dashboard、Settings 三处统一使用 `QuotaTheme` 深色 quota-meter 风格。

## 验证

- `swift build`：与 `CodingPlanMonitor` executable 一起编译成功。
- `./scripts/run_tests.sh`：`34 tests / 7 suites passed`（新增 `QuotaFormatTests` 5 条）。
- `./.build/debug/CodingPlanMonitor` 启动 smoke：进程正常存活（无可用 display 无法截图）。
- UI 预览图（示例数据离屏渲染）：[`docs/phase3/screenshots/`](phase3/screenshots/)（`dashboard.png` / `menubar.png` / `settings.png`）

## 尚未做（Phase 4）

- KeychainService（目前 `AppState.live()` 用环境变量作 dev shortcut）
- SQLite 历史与真正的 QuotaChartView 数据
- macOS 通知
