# Phase 4 — 持久化和通知

日期：2026-12-26

## 已实现

| 文件 | 内容 |
|---|---|
| `Services/KeychainService.swift` | `CredentialStore` 协议 + `KeychainService`（Security.framework，`kSecClassGenericPassword`，`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）；`ProviderCredentialStore` 按 `provider.<id>.apiKey` account 存取。 |
| `Storage/QuotaDatabase.swift` | SQLite（系统 `SQLite3`）：`quota_snapshots` + `quota_dimensions` 两表 + 索引；存 provider_id、dimension_id、total、used、remaining、used_percent、remaining_percent、fetched_at、reset_at、expires_at、raw_json，满足 §7 的至少字段要求。 |
| `Storage/QuotaRepository.swift` | 高层 facade：`record` / `recordAll` / `history(providerID:dimensionID:limit:)` / `snapshotCount`。 |
| `Services/NotificationService.swift` | `QuotaNotificationEvaluator` 纯状态机 + `NotificationService`（`UNUserNotificationCenter`）：默认 warning <20%、critical <10%、exhausted 0%、queryFailure / authenticationFailed 独立 category；状态 key 去重 + 恢复后重新进入告警周期。 |
| `Views/AppState.swift` | `AppState.live()` 先从 Keychain 读 API key（env 作 dev fallback）；refresh 后 `repository.recordAll`、`history` 重新加载、`notificationService.process`；`chartSeries` 喂 `QuotaChartView`。 |
| `Views/DashboardView.swift` | `QuotaChartView(series: state.chartSeries)` 显示历史剩余比例。 |

## 关键行为

- **同一额度状态不重复通知**：`NotificationEvaluator` 以 `providerID|dimensionID` 记录上次 category；相同状态不再返回 notification。
- **恢复后重启告警周期**：remaining 回到正常阈值以上时清除状态 key，下次再低会重新通知。
- **查询失败 vs 额度不足**：`queryFailure` / `authenticationFailed` 使用独立 key + 独立 category，不同模板。
- **阈值可配置**：`QuotaNotificationThresholds(warning:critical:)`（默认 20/10），由 `AppSettings` 的 `lowThresholdPercent` / `criticalThresholdPercent` 传入。
- **Token 不进日志/配置**：`KeychainService` 不打印内容；`provider.secret` 只通过 `SecItemCopyMatching` 返回；Provider key 默认从 Keychain。
- `QuotaDatabase.defaultDatabaseURL()` = `~/Library/Application Support/CodingPlanMonitor/quota.sqlite3`。

## 测试（新增）

- `Tests/StorageTests/QuotaDatabaseTests.swift`：insert 字段完整、provider/dimension 过滤、关闭重开持久化、deleteAll、repository recordAll
- `Tests/ServiceTests/NotificationServiceTests.swift`：阈值边、去重、恢复重入、queryFailure/auth 分类、可配置阈值、无 center 也可评估
- `Tests/ServiceTests/KeychainServiceTests.swift`：ProviderCredentialStore account 路由、真实 Keychain 临时 service roundtrip（测试后删除）

## 验证

- `swift build` ✅
- `./scripts/run_tests.sh` → **46 tests / 10 suites passed**（含真实 Keychain roundtrip；测试 service 已清理）

## 备注

- `AppState.live()` 的 Keychain → env 顺序是 Phase 4 接入点；尚未做「在 Settings 里编辑 API Key」的输入表单（留待 Phase 5 打磨 / 可另加）。
