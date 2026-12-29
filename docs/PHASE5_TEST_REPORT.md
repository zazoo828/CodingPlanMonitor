# Phase 5 测试报告

日期：2026-12-26 · 环境：macOS arm64、Swift 6.3.2（CommandLineTools）

## 运行方式

```bash
cd CodingPlanMonitor
./scripts/run_tests.sh     # Swift Testing，需显式 -F / rpath（本机无 Xcode）
```

结果：**51 tests / 12 suites passed**（2026-12-26 本机）

| 类别 | 覆盖 | 测试文件（条数） |
|---|---|---:|
| 模型 | Codable、阈值派生、状态枚举 | `Tests/ModelTests/QuotaModelTests.swift` (4) |
| Provider Mock（GLM） | 实测 fixture 解析、裸 Authorization、unit 分类、错误码、超时 | `Tests/ProviderTests/GLMProviderTests.swift` (8) |
| Provider Mock（MiniMax） | 百分比窗口、weekly_status=3 隐藏、legacy fallback、1016 | `Tests/ProviderTests/MiniMaxProviderTests.swift` (6) |
| Provider Mock（StepFun） | credit_buckets、allowed=false、空桶、401 | `Tests/ProviderTests/StepProviderTests.swift` (5) |
| 网络异常 / Token 过期 | URLError.timeout、HTTP 500、HTTP 401、GLM 1000、MiniMax 1016 | 见以上 ProviderTests + `QuotaManagerTests` |
| 服务/调度 | 并发隔离、重试、阈值、`RefreshScheduler` | `Tests/ServiceTests/QuotaManagerTests.swift` (4)、`RefreshSchedulerTests.swift` (2) |
| 启动 / 休眠恢复 | `AppState.start()` 立即刷新；`NSWorkspace.didWakeNotification` 触发刷新；手动刷新时间 | `Tests/ServiceTests/AppLifecycleTests.swift` (3) |
| 长时间运行 | 200 次连续 `refreshAll` 状态一致；1000 次 evaluator 只发 1 条通知 | `Tests/ServiceTests/LongRunningTests.swift` (2) |
| SQLite 历史 | 必存字段、过滤、重开持久化、deleteAll、repository | `Tests/StorageTests/QuotaDatabaseTests.swift` (4) |
| 通知 | 20/10/0 阈值、去重、恢复重入、queryFailure/auth 分类、可配置阈值 | `Tests/ServiceTests/NotificationServiceTests.swift` (6) |
| Keychain | ProviderCredentialStore 账号路由；真实 Keychain 临时 service roundtrip | `Tests/ServiceTests/KeychainServiceTests.swift` (2) |
| UI Formatting | 状态文案、summary、menuTitle/accent、catalog | `Tests/ViewTests/QuotaFormatTests.swift` (5) |

## 已覆盖的要求

- Provider Mock：所有 Provider 用 `StubHTTPClient` 注入响应，不访问网络。
- 网络异常：timeout（isRetryable）、HTTP 500、JSON 解析失败、业务错误。
- Token 过期：GLM `code:1000`、MiniMax `1016`、StepFun HTTP 401 → `authenticationFailed`（不显示 0%）。
- 长时间运行：200 次 refresh 循环 / 1000 次通知评估；无状态膨胀、无重复通知。
- macOS 启动与休眠恢复：`AppState.start()` 立即 refresh；`NSWorkspace.didWakeNotification` 触发 refresh（3 条测试）。
- 真机 Keychain roundtrip：临时 service 写入→读回→删除；测试后无残留（`security dump-keychain` 无 `com.codingplanmonitor.unittest`）。
- App：`swift build` + `./scripts/build_app.sh` 成功；`plutil -lint` OK；`codesign --verify --deep --strict` OK；`.app` 进程启动 2s 存活（无 crash）。

## 未自动化（人工/环境限制）

- 真实官网页面与接口数值交叉（Phase 1 已做 live probe）；这轮没有再打实际接口。
- 长时间 24h 真实运行（本报告用 200 次循环代替）。
- macOS 真机睡眠/唤醒事件：用 `NSWorkspace.didWakeNotification` 通知单测模拟，未真的让系统休眠。
- 通知权限弹窗与通知横幅：headless 无 display 环境无法截图；`NotificationService` 的 evaluator 已单测。
