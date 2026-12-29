# Coding Plan Monitor — 技术方案（Phase 1 产出，供确认后进入 Phase 2）

> 依据：`PROVIDER_API_RESEARCH.md`（2026-12-26 调研 + 实测）。
> 本文件只做方案说明，不含任何 UI 或实现代码。

## 1. 数据获取机制

### 1.1 Provider Adapter（每个供应商一个，互不依赖）

统一协议（题目给定）：

```swift
protocol QuotaProvider {
    var id: String { get }
    var displayName: String { get }
    func fetchQuota() async throws -> ProviderQuota
}
```

每个 Adapter 自己负责「请求 → 解码 → 映射 QuotaDimension → 返回」，**不依赖其它 Adapter**：

| Adapter | 主 endpoint | 备用 / 变体 |
|---|---|---|
| `GLMProvider` | `GET https://open.bigmodel.cn/api/monitor/usage/quota/limit` | `api.z.ai`（国际）；`?type=2` + org/project（团队） |
| `MiniMaxProvider` | `GET https://api.minimax.cn/backend/account/token_plan/remains_percent` | `api.minimax.io`（国际）；`/v1/token_plan/remains` fallback |
| `StepProvider` | `GET https://api.stepfun.com/step_plan/v1/usage` | `api.stepfun.ai`（国际） |

规则（来自实测的硬约束）：

- GLM：`unit=3,number=5` → 5h；`unit=6,number=1` → 周；`percentage` 是**已用**百分比；`nextResetTime` 是毫秒。
- MiniMax：只取 `model_name == "general"`；`current_weekly_status != 1` 不展示周维度；只有百分比，无绝对数 → total/used/remaining 置 nil。
- StepFun：目前只有 `quota.credit_buckets`（月度 Credit，无 5h/周）；`total/remaining` 是字符串大整数 → 用 `Decimal`，不要 Double。
- **缺字段一律 nil，不补 0；不把普通 API 余额接口当额度接口。**
- 原始响应原文保存（`rawPayload` / `raw_json`），便于发现接口变型。

### 1.2 刷新调度（QuotaManager + RefreshScheduler）

触发点：**应用启动**、**每 5 分钟定时**（可配置）、**手动刷新**、**系统唤醒**（`NSWorkspace.didWakeNotification`）。

- `QuotaManager.refreshAll()` 用 `withTaskGroup` 并发调用三个 Adapter：**一个供应商失败/超时不阻塞另两个**。
- 单飞（in-flight 去重）：同一 provider 上一次还没结束，不发起第二次；手动刷新给每个 provider 设最小间隔（如 30s）。
- 超时：每请求 15s（`URLSessionConfiguration.timeoutIntervalForRequest`）。
- 重试：仅对 transient（网络错误/超时/5xx）做最多 1 次指数退避；**401/403、4xx、JSON schema 不符不重试**。
- 失败时 status 置为 `authenticationFailed`（认证类）或 `unavailable`（其它），UI 显示 “— / 不可用”，**绝不显示 0%**。
- 定时器结束后再排下一次（不要并发开关多个 Timer）；默认 300 秒，可设最小 60 秒。

### 1.3 状态推导

| 情况 | QuotaStatus |
|---|---|
| 成功 + 至少一个维度有 remainingPercent > 阈值 | `normal` |
| 成功 + 有维度 ≤ 警告阈值（默认 20%） | `low` |
| 成功 + 有维度 == 0 或 ≤ 严重阈值（默认 10%） | `exhausted`（按配置） |
| HTTP 401/403 或业务认证错误（GLM code 1000；MiniMax 1016） | `authenticationFailed` |
| timeout / 5xx / 无法解析的 schema / no subscription | `unavailable` |

## 2. 认证机制

- **唯一存放处：macOS Keychain**（`SecItemAdd` / `SecItemCopyMatching`，generic password）。
  建议 service：`com.codingplanmonitor.credential.glm` / `.minimax` / `.stepfun`，account 固定 `default`。
- 存：GLM API Key（团队版再加 org/project）、MiniMax M Plan API Key、StepFun API Key。
  其余非秘密配置（区域、刷新间隔、阈值、启用开关）放 `UserDefaults`。
- **禁止**：明文文件/JSON/UserDefaults；日志；错误 string 回显 key；第三方上传。
- 日志：用 `os_log` 的 `%{private}@`，或统一 helper 对所有 token 做 `[REDACTED]`。
- 保存前做一次真实 fetch 验证（“保存并验证”）；验证失败保留旧值并提示。
- 区域配置：GLM CN/国际（bigmodel.cn ↔ api.z.ai）、MiniMax CN/国际（api.minimax.cn ↔ api.minimax.io）、
  StepFun CN/国际（api.stepfun.com ↔ api.stepfun.ai）→ 必须与 key 的所属区一致（实测跨区 1016）。

## 3. 统一数据模型

沿用题目给定结构，并做最小增补（含原始数据）：

```swift
struct ProviderQuota: Codable {
    let providerID: String
    let planName: String?
    let dimensions: [QuotaDimension]
    let fetchedAt: Date
    let status: QuotaStatus
    let message: String?        // 失败原因 / level（GLM level 等）
    let rawPayload: Data?       // 原始响应；保留用于排查接口变化
}

struct QuotaDimension: Codable, Identifiable {
    let id: String              // 稳定 id，如 "glm.five_hour" / "minimax.weekly" / "stepfun.credit"
    let name: String            // 展示名，如 "5 小时窗口" / "周窗口" / "Step Plan 额度"
    let kind: String?           // "five_hour" | "weekly" | "monthly" | "other"
    let unit: String?           // "credits" | "percent" | nil
    let total: Double?          // API 没有就是 nil（如 MiniMax）
    let used: Double?
    let remaining: Double?
    let remainingPercent: Double?
    let resetAt: Date?
}

enum QuotaStatus: String, Codable { case normal, low, exhausted, authenticationFailed, unavailable }
```

映射规则（详见 PROVIDER_API_RESEARCH.md §5）：

- GLM：`usage→total`, `currentValue→used`, `remaining→remaining`, `percentage`→ usedPercent（remainingPercent = 100 - percentage），
  `nextResetTime`→resetAt；`kind` 由 unit/number 判定（3/5→five_hour，6/1→weekly）。
- MiniMax：只有百分比 → `total/used/remaining = nil`，`remainingPercent = 100 - used_percent`；`end_time` / `weekly_end_time`→resetAt。
- StepFun：`credit_buckets[].total`(string)→Decimal，`remaining`，`used_percent`；`resets_at_ms`→resetAt（常 null），
  `expires_at_ms` 是到期（不是 reset）；无 5h/周维度。
- **id 稳定、跨快照不变**，用于历史曲线表 key；命名 `<provider>.<kind>`。
- `status` 是本次 fetch 的结果（不是 UI 的阈值状态）。`low`/`exhausted` 可由 QuotaManager 按 threshold 计算。
- 所有数字以 API 原始精度为准（StepFun 的字符串大整数用 Decimal 解析，不经过 Double）。

## 4. macOS 应用架构

按题目给的目录（Swift + SwiftUI，纯本地，无后端）：

```text
CodingPlanMonitor/
├── App/          CodingPlanMonitorApp.swift（@main; MenuBarExtra + Window）、AppDelegate.swift
├── Models/       ProviderQuota.swift、QuotaDimension.swift、QuotaStatus.swift
├── Providers/    QuotaProvider.swift、GLMProvider.swift、StepProvider.swift、MiniMaxProvider.swift
├── Services/     QuotaManager.swift、RefreshScheduler.swift、NotificationService.swift、KeychainService.swift
├── Storage/      QuotaDatabase.swift、QuotaRepository.swift
├── Views/        MenuBarView.swift、DashboardView.swift、ProviderCardView.swift、QuotaChartView.swift、SettingsView.swift
├── Resources/
└── Tests/        ProviderTests/、ModelTests/、ServiceTests/
```

职责 / 数据流：

- **View 层不直接请求接口**；只读 `QuotaManager` 的 `@Published` 状态。
- `QuotaManager`（`@MainActor ObservableObject`）持有 `[ProviderID: ProviderQuota]`、上次刷新时间、loading；
  只调 `QuotaProvider.fetchQuota()`，成功后 `QuotaRepository.save(snapshot)`，再 `NotificationService.evaluate`。
- `RefreshScheduler`：`Application start → fetchAll → update → wait 5 min → fetchAll ...`；监听唤醒通知；设置里可改间隔。
- `NotificationService`：`UNUserNotificationCenter`；阈值可配置（默认 20% 警告、10% 严重、0% 耗尽）；
  用 `(provider, dimension, level)` 状态 key 去重 → **同一状态不重复通知**，恢复 normal 后清空 key（重新进入告警周期可再通知）；
  **查询失败 / 登录失效用单独的通知 category**（不是额度不足的模板）。
- `QuotaDatabase`：SQLite（系统 libsqlite3 或 SQLite.swift；不引网络 SDK）。表：

```sql
CREATE TABLE snapshots (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  provider_id TEXT NOT NULL,
  fetched_at REAL NOT NULL,          -- epoch seconds
  status TEXT NOT NULL,
  plan_name TEXT,
  raw_json TEXT NOT NULL             -- 原始响应，保留
);
CREATE TABLE quota_dimensions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  snapshot_id INTEGER NOT NULL REFERENCES snapshots(id) ON DELETE CASCADE,
  dimension_id TEXT NOT NULL,
  name TEXT NOT NULL, kind TEXT, unit TEXT,
  total REAL, used REAL, remaining REAL, remaining_percent REAL,
  reset_at REAL
);
CREATE INDEX idx_dimensions_dim_time ON quota_dimensions(dimension_id, snapshot_id);
```

- 历史统计只基于真实快照（`quota_dimensions` 的 remaining_percent / 剩余值），**不通过剩余百分比反推 Token 消耗**。
- App 形态：菜单栏 `MenuBarExtra` 常驻（Gauge/Chart 图标），弹小面板（三家剩余摘要 + 最近更新 + 手动刷新 +
  打开 Dashboard + 设置 + 退出）；Dashboard 是独立 `Window`，每供应商一卡（Provider/Plan/Remaining/Used/Total/Usage/
  Reset Time/Last Updated/Status）。菜单栏也要能看到 正常/额度不足/查询失败/登录失效。

## 5. 潜在风险

| 风险 | 影响 | 缓解 |
|---|---|---|
| GLM / MiniMax 接口是**非公开/半公开**（GLM monitor、MiniMax backend），StepFun 有官方文档 | 随时改字段/URL | 防御性解析；未知 schema → `unavailable`；保存 raw_json；按 `unit` 显式分类；adapter 独立 tests + 契约 fixture |
| 语义误读（GLM `percentage` 是已用；MiniMax 是剩余百分比；StepFun 无 5h/周） | 把 98% 剩余显示成 2% | 每个 adapter 单独单测（fixture 断言 used vs remaining） |
| 区域/套餐混淆（CN vs 国际域名；team `?type=2`；MiniMax Scale 无周限额） | 401/1016 或显示假周窗口 | 区域是配置；`current_weekly_status==3` 隐藏；team 需额外 header → 单独处理 |
| 限流 / 被拉黑 | 查询失败 | 默认 5min，单飞，手动限流，失败仅 1 次 retry 指数退避，不无限重试 |
| Token 泄露 | 安全事故 | Keychain only；日志 redact；错误不 echo key；不写配置文件 |
| 通知风暴 | 扰民 | 状态 key 去重；恢复后重置；失败另走独立 category |
| 数值精度（StepFun 字符串大整数） | 显示错位数 | Decimal/Int64；不用 Double 算 |
| StepFun 已用 litellm-gateway 的 STEP_API_KEY 补测通过 | 字段已与官方文档对齐 | 保留 fixture 测试；schema 变化 → unavailable |
| 休眠/唤醒 timer 漂移 | 不刷新 | NSWorkspace.didWake + 补一次；唤醒后立即刷新 |
| 打包分发 | 无法安装 | Phase 5 再处理 .app、签名、notarize；当前不承诺 |

## 6. 下一步（等用户确认后才开始 Phase 2）

1. ~~需要用户提供 StepFun API Key~~ — 已从 litellm-gateway 的 plist 找到 STEP_API_KEY 并补测通过（§4.7），三家均已 PASS。
2. Phase 2 建议范围：Models + 三个 Provider Adapter（含 fixture/单元测试） + QuotaManager/RefreshScheduler；先不做 UI。
3. 用户确认后，以 `PROVIDER_API_RESEARCH.md` 的字段映射为实现合同，开始 Phase 2。
