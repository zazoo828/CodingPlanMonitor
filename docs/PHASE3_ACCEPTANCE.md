# Phase 3 UI 验收核对

对应需求 §2 / §9 Phase 3：

| 要求 | 实现 | 证据 |
|---|---|---|
| 菜单栏应用 | `MenuBarExtra("Coding Plan Monitor", systemImage: "gauge")` + `.menuBarExtraStyle(.window)` | `App/CodingPlanMonitorApp.swift` |
| 菜单栏图标 Gauge/Chart | SF Symbol `gauge` | 同上 |
| 三家当前剩余额度 | 深色 quota meter：每家 block，每窗口「5 小时额度 / 周额度」行 + 百分比 + 进度条 | `Views/MenuBarView.swift`、`docs/phase3/screenshots/menubar.png` |
| 最近更新时间 | 「上次刷新：HH:mm:ss」 | `MenuBarView.footer` |
| 手动刷新按钮 | 「手动刷新」→ `state.requestRefresh()` | 同上 |
| 打开完整 Dashboard | `openWindow(id: "dashboard")` | 同上 |
| 设置 / 退出 | `SettingsLink` / `NSApp.terminate` | 同上 |
| 状态区分 | 正常 / 额度不足 / 额度耗尽 / 登录失效 / 查询失败 | `QuotaFormat.statusLabel` + `QuotaFormatTests` |
| Dashboard 独立窗口 | `Window("Coding Plan Monitor — Dashboard", id: "dashboard")` | `App/CodingPlanMonitorApp.swift` |
| 每供应商一张卡片 | `LazyVGrid` + `ProviderCardView` | `Views/DashboardView.swift` |
| 卡片字段 | Provider / Plan / Remaining / Used / Total / Usage / Reset Time / Last Updated / Status | `Views/ProviderCardView.swift` |
| 动态结构，不能假设 5h/周 | 按 `quota.dimensions` ForEach；StepFun 仅 1 条 monthly credit | 同上 |
| 历史统计预留 | `QuotaChartView` 占位，标注 Phase 4 | `Views/QuotaChartView.swift` |
| 设置界面 | 刷新间隔 + 告警阈值 | `Views/SettingsView.swift` + `Services/AppSettings.swift` |
| 视觉统一 | 三处共用 `QuotaTheme` 深色 quota meter 风格 | `Views/QuotaTheme.swift`、三张截图 |

## 验证结果

- `swift build` 成功 → `CodingPlanMonitor` executable 生成
- `./scripts/run_tests.sh` → **34 tests / 7 suites passed**（含 5 条 View/Formatting 测试）
- App 启动 smoke：进程存活，不崩溃
- 效果图：`docs/phase3/screenshots/{dashboard,menubar,settings}.png`
