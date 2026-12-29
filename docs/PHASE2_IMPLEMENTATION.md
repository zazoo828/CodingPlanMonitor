# Phase 2 核心功能实现

日期：2026-12-26 · 依据：Phase 1 `PROVIDER_API_RESEARCH.md` / `docs/PHASE1_TECH_PLAN.md`

## 已实现

| 模块 | 文件 | 说明 |
|---|---|---|
| 统一模型 | `Models/QuotaStatus.swift`、`QuotaDimension.swift`、`ProviderQuota.swift` | 题目给定结构 + 可选 `kind` / `unit` / `usedPercent` / `expiresAt` / `message` / `rawPayload` |
| Provider 协议 | `Providers/QuotaProvider.swift` | `QuotaProvider` + `ProviderError`（统一 status 分类 + isRetryable） |
| HTTP | `Providers/HTTPClient.swift`、`ProviderSupport.swift` | 可注入 `HTTPClient`；生产用 URLSession，timeout 15s；HTTP/transport 错误处理 |
| GLM | `Providers/GLMProvider.swift` | `/api/monitor/usage/quota/limit`，裸 Authorization；unit 3/5→5h、6/1→周；`percentage` 是已用% |
| MiniMax | `Providers/MiniMaxProvider.swift` | M Plan `remains_percent`，Bearer；百分比字符串、`current_weekly_status==3` 隐藏周窗口 |
| StepFun | `Providers/StepProvider.swift` | `/step_plan/v1/usage`，Bearer；credit_buckets 字符串大整数、`resets_at_ms` 可 nil、`expires_at_ms` |
| 调度 | `Services/QuotaManager.swift` | 并发 TaskGroup（单家失败不阻塞）、最多 1 次 transient 重试（4xx/auth 不重试）、low/exhausted 阈值 |
| 周期刷新 | `Services/RefreshScheduler.swift` | 启动立即执行 + 每 300s 重复 + `refreshNow()` 手动/唤醒入口 |

## 测试

- `Tests/ModelTests/QuotaModelTests.swift`
- `Tests/ProviderTests/GLMProviderTests.swift`、`MiniMaxProviderTests.swift`、`StepProviderTests.swift`
- `Tests/ServiceTests/QuotaManagerTests.swift`、`RefreshSchedulerTests.swift`
- fixtures：`Tests/Fixtures/*.json`（来源 Phase 1 实测脱敏样例）

结果：**29 tests / 6 suites 全部通过**（`./scripts/run_tests.sh`）。

## 真实接口 live smoke（2026-12-26 12:52 CST）

用 `QuotaManager` + 三个真实 Provider（凭据来自本机 zcode config / Keychain / litellm plist，未写入代码）跑了一次：

- `glm` → `status=normal`，2 维：5h `total 12000, used 423, remaining 11576, usedPercent 3`；周 `60000 / 6682 / 53317 / 11`
- `minimax` → `status=normal`，2 维：5h `usedPercent 0, remainingPercent 100`；周 `30 / 70`
- `stepfun` → `status=normal`，1 维：`total 20000000000, used 4559449646, remaining 15440550354, usedPercent 22.79724823`

三家均通过统一 `QuotaManager` 并发取数成功，与 Phase 1 的 Python probe 一致。

## 未做（留到 Phase 3+）

- 没有 Views / MenuBarExtra / Dashboard（Phase 3）
- 没有 KeychainService / SQLite / 通知（Phase 4）
- 没有 App 打包（Phase 5）
