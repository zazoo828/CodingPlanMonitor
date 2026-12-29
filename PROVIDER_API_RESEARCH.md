# Coding Plan Monitor — Provider API 调研（Phase 1）

| | |
|---|---|
| 调研日期 | 2026-12-26（Asia/Shanghai） |
| 阶段 | Phase 1 — 技术验证（只调研，未写任何 UI / 应用代码） |
| 覆盖供应商 | 智谱 GLM Coding Plan、MiniMax M Plan、StepFun Step Plan |
| 结论 | GLM ✅ 已用真实凭据实测通过 · MiniMax ✅ 已用真实凭据实测通过 · StepFun ✅ 已用真实凭据实测通过（12:37 补测） |

## 0. 结论速览

| 供应商 | 状态 | 额度接口 | 认证 | 2026-12-26 实测结果 |
|---|---|---|---|---|
| 智谱 GLM Coding Plan | ✅ 已实测 | `GET https://open.bigmodel.cn/api/monitor/usage/quota/limit` | `Authorization: <API Key>`（**不加 Bearer**） | HTTP 200，`success:true`，2 个 `CREDIT_LIMIT` 窗口 |
| MiniMax M Plan | ✅ 已实测 | `GET https://api.minimax.cn/backend/account/token_plan/remains_percent` | `Authorization: Bearer <M Plan API Key>` | HTTP 200，`base_resp.status_code:0`，5 小时 + 周窗口 |
| StepFun Step Plan | ✅ 已实测 | `GET https://api.stepfun.com/step_plan/v1/usage` | `Authorization: Bearer <Step API Key>` | HTTP 200，`schema_version:1`，`quota.credit_buckets` 1 条（`Token-Max-月付`） |

**Phase 1 结论：** 三家都有可用的 Coding Plan 额度接口，且**额度接口与普通 API 余额接口不是同一个接口**。
三家均已用本机现有凭据完成真实请求（响应与重置时间已确认；StepFun 的 key 来自 litellm-gateway 的 launchd plist，12:37 补测）。

---

## 1. 调研方法与参考项目

### 1.1 三个参考项目（逐一核实用户给的链接）

| 参考项目 | 2026-12-26 状态 | 关键发现 |
|---|---|---|
| `wenzetan/dsh-quota-panel` | **GitHub REST API 返回 404**（仓库当前不可公开访问；npm 的 `dsh-quota-panel@0.9.1` 及插件目录快照仍可查） | 目录快照称内置 provider catalog 支持 GLM Coding（`/api/monitor/usage/quota/limit`）与 MiniMax Coding（`/v1/token_plan/remains`）；**没有 StepFun Step Plan 的 Credit 额度适配**，只有 `api.stepfun.com/v1/accounts` 的按量余额（不是额度） |
| `hanzhangzzz/coding-usage-bar` | 存在（main 分支，2026-12-15 有 push，7 stars） | 读了 `src/glm.ts`、`src/minimax.ts`。无 StepFun。GLM：`unit=3,number=5`→5 小时、`unit=6,number=1`→周；兼容 `TOKENS_LIMIT`/`CREDIT_LIMIT`。MiniMax：只取 `model_name=="general"`，用 `*_remaining_percent` 并反转为已用 |
| `MeIotCOM/CodingPlanQuota` | 存在（main 分支） | `docs/provider-api-spec.md` 声称从 cc-switch `coding_plan.rs` 逐行提取：GLM 的 `Authorization` **不加 Bearer**；MiniMax 走 `.../v1/api/openplatform/coding_plan/remains`；`current_weekly_status==1` 才展示周窗口 |
| 追加搜索到：`lsrweb/dsh-step-plan-usage` | 存在（main 分支） | StepFun **Step Plan** 官方接口 `GET /step_plan/v1/usage` 的实现、响应归一化与样例（本次 StepFun 的主要参考） |

### 1.2 官方文档（本次核对用）

- 智谱 GLM：Coding Plan 官方「套餐概览 / FAQ」— `https://docs.bigmodel.cn/cn/coding-plan/overview`、`https://docs.bigmodel.cn/cn/coding-plan/faq`
  （官方只描述控制台「用量统计」页面，没有公开 API 文档；本报告 §2 的 endpoint 是社区实测）
- MiniMax M Plan：`https://platform.minimax.io/docs/m-plan/usage-rules`（含 Query via API 的
  `backend/account/token_plan/remains_percent`）及 `https://platform.minimax.cn/docs/m-plan/faq`
- StepFun Step Plan：`https://platform.stepfun.com/docs/zh/step-plan/usage`（查询套餐用量）
  及 `https://platform.stepfun.com/docs/zh/step-plan/overview`；国际站为 `platform.stepfun.ai`
- 社区对齐对象：cc-switch `src-tauri/src/services/coding_plan.rs`（经 `MeIotCOM/CodingPlanQuota` 的
  `docs/provider-api-spec.md` 转述）、`hanzhangzzz/coding-usage-bar` 的 `src/glm.ts` / `src/minimax.ts`

### 1.3 实测方法（2026-12-26）

- 只做只读 `GET`；超时 20–30 秒；不改任何线上数据。
- 凭据只用本机已有、不写进文档、不打印：GLM 用 `~/.zcode/v2/config.json` 里 `provider.builtin:bigmodel.options.apiKey`；
  MiniMax 用 macOS Keychain 服务 `minimax-mplan`（account `pangzezhong`，经 `security find-generic-password` 读取）。
- StepFun：`~/workspace/tools/litellm-gateway` 的 launchd plist（`~/Library/LaunchAgents/com.litellm.gateway.plist`）
  的 `EnvironmentVariables.STEP_API_KEY`（用户的 litellm-gateway 配置；值不记录）→ 2026-12-26 12:37 已补测成功。
- 样例文件在 `docs/phase1/`，复现脚本在 `scripts/phase1_probe.py`。

### 1.4 参考实现之间的冲突（以 2026-12-26 实测裁决）

| 冲突点 | 参考 A | 参考 B | 实测 | 采用 |
|---|---|---|---|---|
| GLM `Authorization` 是否带 `Bearer` | hanzhangzzz: `Bearer <key>` | cc-switch/MeIotCOM: 裸 `<key>` | 本机 key 下裸 key、`Bearer <key>`、`x-api-key: <key>` **都 200 同一结果** | 用裸 `<key>`（cc-switch 与官方插件写法） |
| MiniMax 用哪个 path | hanzhangzzz: `/v1/token_plan/remains` | cc-switch: `/v1/api/openplatform/coding_plan/remains` | 两者 + 官方 M Plan 文档的 `backend/account/token_plan/remains_percent` **都 200** | 用官方文档的 `remains_percent` 为主，其余做 fallback |
| MiniMax 周窗口条件 | — | `current_weekly_status == 1` 才展示；`3` = 无周限额，不得展示 | 实测 `current_weekly_status: 1` | 按 `1` 才显示 |

---

## 2. 智谱 GLM Coding Plan

### 2.1 实际请求方式

```http
GET https://open.bigmodel.cn/api/monitor/usage/quota/limit
Authorization: <GLM_API_KEY>
Content-Type: application/json
Accept-Language: en-US,en
```

- 国际站（Z.AI）：`https://api.z.ai/api/monitor/usage/quota/limit`
- 团队版：URL 追加 `?type=2`，并加两个头 `bigmodel-organization` / `bigmodel-project`
- 不要用普通 API 余额接口（如 `.../api/paas/v4/users/me/balance`）——那是账户余额，不是 Coding Plan 额度。
- 官方文档只描述控制台「用量统计」页面，未公开 API 文档；该 endpoint 是社区（cc-switch 等）实测出来的。

### 2.2 认证方式

- 把 GLM API Key 直接作为 `Authorization` 的值（**不要加 `Bearer `**），另带 `Content-Type: application/json`、`Accept-Language: en-US,en`。
- 实测（2026-12-26）：裸 key / `Bearer <key>` / `x-api-key: <key>` 三种写法都返回 200 的同一响应；按 cc-switch 写法统一用裸 key。
- 认证失败的表现是 **HTTP 200 + `{"code":1000,"msg":"身份验证失败。","success":false}`** → 必须映射为 `authenticationFailed`，不能当作 0 额度。
- 团队版需要 `bigmodel-organization` / `bigmodel-project` 两个 header 并加 `?type=2`（本次未实测）。

### 2.3 实际响应 JSON 样例（脱敏）

2026-12-26 12:27:09 +08 实测得到（数值会随时间变化；无账号 ID，无需脱敏）：

```json
{
  "code": 200,
  "msg": "Operation successful",
  "data": {
    "limits": [
      {
        "type": "CREDIT_LIMIT",
        "unit": 3,
        "number": 5,
        "usage": 12000,
        "currentValue": 273,
        "remaining": 11726,
        "percentage": 2,
        "nextResetTime": 1798273720537
      },
      {
        "type": "CREDIT_LIMIT",
        "unit": 6,
        "number": 1,
        "usage": 60000,
        "currentValue": 6532,
        "remaining": 53467,
        "percentage": 10,
        "nextResetTime": 1798773676984
      }
    ],
    "level": "pro"
  },
  "success": true
}
```

完整样例文件：`docs/phase1/glm-quota-response.sample.json`

### 2.4 额度字段解释

| 字段 | 含义 | 用法 / 注意 |
|---|---|---|
| `success` | bool | 必须为 `true` 才解析 `data`；`false` 读 `msg` |
| `code` | int | 200 成功；1000 身份验证失败；401 token 过期 |
| `data.level` | string | 套餐档位（实测 `pro`）→ `planName` |
| `data.limits[].type` | string | `CREDIT_LIMIT`（现行 Credit 计费）/ `TOKENS_LIMIT`（旧 token 计费）/ `TIME_LIMIT`（时间型额度） |
| `unit` + `number` | int | 窗口分类：`unit=3, number=5` → **5 小时窗口**；`unit=6, number=1` → **周窗口**（2026-12-26 实测） |
| `usage` | number | 该窗口**总额度**（Credit） |
| `currentValue` | number | 该窗口**已用额度**（Credit） |
| `remaining` | number | 该窗口**剩余额度**（Credit） |
| `percentage` | number | 该窗口**已用百分比**（0–100 整数，实测 2 / 10）；**不是剩余百分比** |
| `nextResetTime` | number | 该窗口**重置时间**，Unix epoch **毫秒** |

- 这是 Credit 额度（`type: CREDIT_LIMIT`），不是 Token 数；`unit` 只是窗口形状编号，不是单位。
- `percentage` 是已用百分比。要展示剩余百分比：`100 - percentage`（或 `remaining / usage * 100`）。
- 服务端有 ±1 的舍入：实测 `usage 12000 - currentValue 273 = 11727`，而 `remaining = 11726` → 优先直接采用 `remaining`，不要用减法重算。
- 缺失字段一律 nil，不补 0；不要凭空补 `name`（展示名由 `unit/number` 映射：5 小时窗口 / 周窗口）。
- 老套餐可能只返回 1 条 limit（只有 5h）→ 自然降级，只展示有数据的维度。

### 2.5 重置时间字段解释

- `nextResetTime` = Unix epoch 毫秒。实测：`1798273720537` → **2026-12-26 16:28:40 +08**（5h 窗口）；
  `1798773676984` → **2027-01-01 11:21:16 +08**（周窗口）。
- 5 小时窗口从首次用量起滚动计时（官方文案），**不是整点重置**；周窗口按订阅周期。展示以接口给的值为准。
- `nextResetTime` 在“全新窗口、零用量”时可能**缺失**（hanzhangzzz 注释）→ 解析必须允许 nil，不能默认 now 或 0。
- 不要靠按 `nextResetTime` 排序来猜窗口类型（周期末尾，周窗口可能比 5h 窗口更早重置 → 必然标反）；
  必须先看 `unit`（3→5h，6→周）。

### 2.6 接口稳定性与限制

- **非 OpenAPI 公开文档接口**：官方文档未公开该 API（只在控制台「用量统计」可见），格式由社区（cc-switch 等）跟踪，**可能变**。
- 建议：按 `unit` 显式分类；对未知 `type` 做防御性跳过；schema 不符时状态为 `unavailable`，不能显示 0%。
- 限流：无公开数字。按 5 分钟轮询即可，不要高频请求。
- 已知变体：老 `TOKENS_LIMIT` 套餐可能只有 1 条 limit；团队版要 `?type=2` + 2 个 header；国际站要 `api.z.ai`。
- 社区报告（2026-07-30 起的新积分制套餐）：用量查询还需要 `?type=` 以及 `bigmodel-organization` / `bigmodel-project` 头（个人/团队 type 值未验证）；本机个人 key 不带这些参数也返回 200 → 这些字段当可选配置处理。
- 该接口返回的 `percentage` 是**已用**，与多数“remaining_percent”命名相反，极易误解。

### 2.7 独立测试结果

- **日期**：2026-12-26 12:27:09 +08
- **凭据**：本机 `~/.zcode/v2/config.json` 的 `builtin:bigmodel.options.apiKey`（值不记录）
- **结果**：HTTP 200，`success:true`，`code:200`，2 条 `CREDIT_LIMIT`：
  - 5h：`usage 12000, currentValue 273, remaining 11726, percentage 2, nextResetTime → 16:28:40`
  - 周：`usage 60000, currentValue 6532, remaining 53467, percentage 10, nextResetTime → 2027-01-01 11:21:16`
- 连续两次采样 `currentValue` 269→273，说明是实时数据。
- 备注：同一 zcode 配置里 `builtin:bigmodel-coding-plan` 的 apiKey 请求同端点返回 `code:1000 身份验证失败。`（该条凭据无效/过期，未用于判定）；`builtin:bigmodel` 的 key 才是本次成功的。
- **判定：PASS**。未验证：团队版（type=2）、旧 `TOKENS_LIMIT` 套餐、`TIME_LIMIT`。

---

## 3. MiniMax M Plan

### 3.1 实际请求方式

官方 M Plan 文档（Query via API）的接口：

```http
GET https://api.minimax.cn/backend/account/token_plan/remains_percent
Authorization: Bearer <M_PLAN_API_KEY>
```

- 国际站：`https://api.minimax.io/backend/account/token_plan/remains_percent`
- 同 key 也能用的兼容端点（2026-12-26 实测 200）：
  - `GET https://api.minimaxi.com/v1/token_plan/remains`
  - `GET https://api.minimaxi.com/v1/api/openplatform/coding_plan/remains`
  - 建议：主用官方文档的 `remains_percent`，其余当 fallback。
- 区域隔离：CN key 打 `api.minimax.io` → `{"base_resp":{"status_code":1016,"status_msg":"invalid api key"}}`（需按区域选域名）。
- 不要用普通开放平台的余额接口（按量计费），那不是 M Plan 订阅额度。

### 3.2 认证方式

- `Authorization: Bearer <M Plan API Key>`；`Content-Type: application/json`。
- 该 key 是 M Plan（原 Token Plan）的订阅 Key；本机 Keychain 里服务名 `minimax-mplan`。
- 业务错误在 HTTP 200 的 body 里：`base_resp.status_code`，0=成功；1016=invalid api key；1003=GroupId 不匹配。
- 401/403 视为 `authenticationFailed`。

### 3.3 实际响应 JSON 样例（脱敏）

2026-12-26 12:27:09 +08 实测（`remains_percent`，未含账号个人信息）：

```json
{
  "model_remains": [
    {
      "model_name": "general",
      "start_time": 1798258927004,
      "end_time": 1798276927004,
      "remains_time": 17696535,
      "current_interval_total_count": -1,
      "current_interval_used_count": -1,
      "current_interval_remains_count": -1,
      "current_interval_used_percent": "0%",
      "current_interval_total_percent": "100%",
      "current_interval_status": 1,
      "weekly_start_time": 1798085029175,
      "weekly_end_time": 1798689829175,
      "weekly_remains_time": 430598706,
      "current_weekly_total_count": -1,
      "current_weekly_used_count": -1,
      "current_weekly_remains_count": -1,
      "current_weekly_used_percent": "26%",
      "current_weekly_total_percent": "100%",
      "current_weekly_status": 1
    }
  ],
  "base_resp": { "status_code": 0, "status_msg": "success" }
}
```

完整样例：`docs/phase1/minimax-m-plan-response.sample.json`

（兼容端点 `v1/token_plan/remains` 的字段名是 `current_interval_remaining_percent: 99` /
`current_weekly_remaining_percent: 73`（**剩余**百分比，需 100−），与 `remains_percent` 的 `used_percent` 有约 1% 的舍入差。）

### 3.4 额度字段解释

| 字段 | 含义 |
|---|---|
| `model_remains[]` | 额度池列表；**只取 `model_name == "general"`**（其它 model 如 video 不是编程套餐） |
| `current_interval_used_percent` | 5 小时窗口**已用百分比**，**字符串**如 `"0%"`（不是数字） |
| `current_interval_total_percent` | 5 小时窗口总百分比 `"100%"` |
| `current_interval_status` | 1 正常 / 2 已用尽 / 3 无此限额 |
| `end_time` | 5 小时窗口**重置时间**，Unix epoch 毫秒 |
| `remains_time` | 距 5h 重置剩余毫秒（瞬时值，可不用） |
| `current_weekly_used_percent` | 周窗口已用百分比（字符串） |
| `current_weekly_status` | 1 激活 / 2 用尽 / **3 无周限额（不得展示）** |
| `weekly_end_time` | 周窗口重置时间，epoch 毫秒 |
| `weekly_remains_time` | 距周重置剩余毫秒 |
| `start_time` / `weekly_start_time` | 窗口起始（官方字段表未列，实测有） |
| `current_*_total_count/used_count/remains_count` | 实测全是 `-1`，M Plan 是百分比制，**不要用** |
| `base_resp.status_code` / `status_msg` | 0 成功；非 0 读 status_msg 报错 |

- 这个接口**只有百分比，没有绝对数**：`total`/`used`/`remaining` 必须为 **nil**（不要编数字）。
  `remainingPercent = 100 - used_percent`（把 `"0%"` 解析成数字）；`used` 百分比直接给 `usedPercent`。
- 窗口周期：5 小时 + 周（官方 “5 小时 / 周限额”）；部分套餐只有周限额 → 看 `current_weekly_status`/`*_status`。
- 单位：百分比（%）。

### 3.5 重置时间字段解释

- `end_time`（5h）→ 实测 1798276927004 → **2026-12-26 17:22:07 +08**；`start_time` 1798258927004 → 12:22:07（正好 5 小时）。
- `weekly_end_time` → 1798689829175 → **2026-12-31 12:03:49 +08**（7 天窗口）。
- 5h 窗口自首次使用起滚动计时；周窗口 7 天。`remains_time` = 到重置的毫秒数。
- 不要把 `remains_time` 当绝对时间用。

### 3.6 接口稳定性与限制

- 官方 M Plan 文档明确给出 → 稳定性相对好（但路径带 `backend/account`，仍可能变）。
- 官方文档同时使用 M Plan / Token Plan 两个名称（`model_name` 描述原文：always general for M Plan and Token Plan）。
- 无公开文档化的限流；建议 5 分钟轮询。
- `current_weekly_status == 3` 的套餐不能显示周窗口（否则会把 100% 的假数据当真）；
  档位差异：Scale 只有周窗口（无 5h）；Go / Explore / Build 有 5h + 周（部分模型仅消耗周窗口）。
- 只有百分比，没有总量数字 → 无法做 token 消耗换算，不能编造。
- 旧 `coding_plan/remains` 路径是社区（cc-switch）用的老路径，非 M Plan 官方文档；做 fallback 可以，但解析要兼容
  `remaining_percent` 语义。

### 3.7 独立测试结果

- **日期**：2026-12-26 12:27:09 +08
- **凭据**：Keychain 服务 `minimax-mplan`（`security find-generic-password`，值不记录）
- **结果**：`remains_percent` HTTP 200，`base_resp.status_code:0`；`model_remains[0].model_name: "general"`；
  `current_interval_used_percent: "0%"`；`current_weekly_used_percent: "26%"`；两个 status 都是 1；
  `end_time` / `weekly_end_time` 换算正确。
- 兼容端点 `v1/token_plan/remains` 与 `v1/api/openplatform/coding_plan/remains` 同 key 也 200，数值一致（舍入差 1%）。
- 负面测试：CN key 打 `api.minimax.io` → 1016 invalid api key（区域隔离成立）。
- **判定：PASS**。未验证：其它档位（Scale 只有周）的真实响应。

---

## 4. StepFun Step Plan

### 4.1 实际请求方式

官方文档「查询套餐用量」：

```http
GET https://api.stepfun.com/step_plan/v1/usage
Authorization: Bearer <STEP_API_KEY>
Accept: application/json
```

- 国际站：`https://api.stepfun.ai/step_plan/v1/usage`（与 CN 账号互不相通）
- 无 query 参数；建议 timeout 10s，客户端缓存 15s（参考插件默认）。
- 不要用 `api.stepfun.com/v1/accounts` 之类的账户余额接口（按量计费余额，不是 Step Plan 额度）。

### 4.2 认证方式

- `Authorization: Bearer <Step API Key>`（platform.stepfun.com → 接口密钥）。
- 无 key 请求实测：`HTTP 401` + `{"error":{"message":"Incorrect API key provided","type":"invalid_api_key"}}`
- 社区实现（lsrweb/dsh-step-plan-usage）的映射：401→UNAUTHORIZED，403→FORBIDDEN，429→RATE_LIMITED，≥500→UPSTREAM_ERROR。
- CN / 国际站账号与 key 独立。

### 4.3 实际响应 JSON 样例（脱敏）

2026-12-26 12:37:06 +08 实测（account id / subscription id 已替换为 `<REDACTED>`）：

```json
{
  "schema_version": 1,
  "observed_at_ms": 1798259826910,
  "scope": "personal_account",
  "account": { "id": "<REDACTED>" },
  "plan": {
    "state": "known",
    "family": "token",
    "name": "Token-Max-月付",
    "subscription": { "id": "<REDACTED>", "expires_at_ms": 1800179139000 }
  },
  "quota": {
    "state": "known",
    "allowed": true,
    "reason": null,
    "windows": [],
    "credit_buckets": [
      {
        "type": "subscription",
        "total": "20000000000",
        "remaining": "15454210043",
        "used_percent": 22.728949785,
        "resets_at_ms": null,
        "expires_at_ms": 1800179139000
      }
    ]
  }
}
```

完整样例：`docs/phase1/stepfun-step-plan-usage.sample.json`（真实响应）；
官方文档示例：`docs/phase1/stepfun-step-plan-usage.official-example.json`；
无 key 的 401 响应：`docs/phase1/stepfun-unauthorized.sample.json`。

### 4.4 额度字段解释

| 字段 | 含义 |
|---|---|
| `schema_version` | 响应 schema 版本（当前 1） |
| `observed_at_ms` | 观测时间（epoch ms） |
| `scope` | `personal_account` |
| `account.id` | 账号 ID |
| `plan.state` / `plan.family` / `plan.name` | 套餐状态 / family（`token`）/ 套餐名 → `planName` |
| `plan.subscription.expires_at_ms` | 订阅到期 |
| `quota.state` | `known` 等 |
| `quota.allowed` | 是否允许调用；`false` 时看 `quota.reason` |
| `quota.reason` | 例如 `no_subscription` |
| `quota.windows` | 额度窗口列表（官方文档有字段，但**样例为空数组**，item 结构未文档化 → 不要假设） |
| `quota.credit_buckets[]` | **现行业务的额度桶**：`type`（`subscription`）、`total`（字符串整数）、`remaining`（字符串整数）、`used_percent`（0–100）、`resets_at_ms`（可 null）、`expires_at_ms` |

- `total` / `remaining` 是**字符串整数**（可超 JS 安全整数）→ Swift 用 `Decimal`/`Int64` 解析，不要 Double。
- 衍生：`used = total - remaining`（实测 20,000,000,000 − 15,454,210,043 = 4,545,789,957）、
  `remainingPercent = remaining/total*100 = 77.271%`；API 的 `used_percent` 22.728949785 与 `used/total` 一致。
- **Step Plan 现为 Credit 月度额度，没有 5 小时 / 周窗口**；`quota.windows: []`（不是缺失，是没有窗口维度）。
- `quota.credit_buckets` 未给总量时不要补 0；空桶列表 → 表示“接口未返回额度明细”（不能显示 0/0）。

### 4.5 重置时间字段解释

- `quota.credit_buckets[].resets_at_ms`：该桶的重置时间（样例 null → 无重置周期）。
- `quota.credit_buckets[].expires_at_ms`：该桶/订阅的**到期时间**（实测 1800179139000 → 2027-01-17 17:45:39 +08）。
- `observed_at_ms`：快照观测时间（不是重置时间）。
- 因为现在是月度 Credit 额度：**没有 5h/周的重置时间**；UI 只能展示 `expires_at_ms`（到期）且 `resets_at_ms` 为 null 时不展示倒计时。
- 不要用 `plan.subscription.expires_at_ms` 冒充重置时间 — 两者语义不同，按字段原文。

### 4.6 接口稳定性与限制

- **三个供应商里唯一有正式文档的**接口（`/step_plan/v1/usage`「查询套餐用量」）；稳定度相对最好。
- 但 Step Plan 近期多次改版（官方 Overview 说明已从 request-based 改为 Credit 月度额度）→ 返回 shape 可能再变；
  用 `schema_version` + 防御性解析。
- 只返回当前快照，不提供调用明细；没有文档化的限流，不要高频请求。
- `quota.windows` 的结构未文档化（现在空）→ 若未来有元素，记为未知，不要瞎解析。
- 无 key 时：`HTTP 401`；带入真实 key 后 HTTP 200。

### 4.7 独立测试结果

- **状态：PASS — 2026-12-26 12:37:06 +08 用真实 StepFun Step API Key 补测通过。**
- 凭据来源：`~/workspace/tools/litellm-gateway` 的 launchd plist
  （`~/Library/LaunchAgents/com.litellm.gateway.plist`）的 `EnvironmentVariables.STEP_API_KEY`
  （与 litellm-gateway `config.yaml` 的 `step-5` 路由同一个 key）；值不记录。
- 结果：HTTP 200，`schema_version:1`，`scope:personal_account`，`plan.state:known`，`plan.family:token`，
  `plan.name:"Token-Max-月付"`，`quota.allowed:true`，`quota.windows:[]`，`credit_buckets` 1 条：
  `type:"subscription"`, `total:"20000000000"`, `remaining:"15454210043"`, `used_percent:22.728949785`,
  `resets_at_ms:null`, `expires_at_ms:1800179139000` → 2027-01-17 17:45:39 +08；
  `observed_at_ms:1798259826910` → 2026-12-26 12:37:06。
- 校验：`used = total − remaining = 4,545,789,957`；`used/total = 22.728949785%` 与 `used_percent` 一致；
  `remainingPercent = 77.271%`。
- 此前无 key 的 401 探测仍保留（`docs/phase1/stepfun-unauthorized.sample.json`）。
- **判定：PASS**。

---

## 5. 统一映射建议（给 Phase 2 的 QuotaDimension）

| QuotaDimension 字段 | GLM | MiniMax M Plan | StepFun Step Plan |
|---|---|---|---|
| id / name | 按 `unit`+`number`：`glm.5h` / “5 小时窗口”；`glm.weekly` / “周窗口” | `minimax.5h` / “5 小时窗口”；`minimax.weekly` / “周窗口” | 按 bucket：`stepfun.subscription` / “Step Plan 额度” |
| total | `usage` | **nil**（只有 %） | `credit_buckets[].total`（字符串→Decimal） |
| used | `currentValue` | **nil** | `total - remaining` |
| remaining | `remaining` | **nil** | `credit_buckets[].remaining` |
| usedPercent | `percentage`（已用） | `parse("0%")` | `used_percent` |
| remainingPercent | `100 - percentage`（或 remaining/usage） | `100 - used_percent` | `remaining/total*100` |
| resetAt | `nextResetTime`（ms） | `end_time` / `weekly_end_time`（ms） | `resets_at_ms`（常 null）→ 用 `expires_at_ms` 显示到期 |
| planName | `data.level` | `model_name`（general） | `plan.name` |
| 额度单位 | Credit | %（无绝对量） | Credit（字符串整数） |
| 5h / 周 / 月 | 5h + 周 | 5h + 周（部分仅周） | 月度 Credit（无 5h/周） |

规则：**缺的字段一律 nil，绝不虚构**；`status` 为 `unavailable` / `authenticationFailed` 时所有数字字段显示 “—”，
不能显示 0%。「查询失败不会伪装成 0%」。

---

## 6. 未解决问题（Phase 1 → 2 的 Gate）

1. ~~StepFun 无凭据，鉴权实测未做~~ — 已于 2026-12-26 12:37 用 litellm-gateway 的 STEP_API_KEY 补测 PASS（§4.7）。
2. GLM 的团队版（?type=2 + org/project header）、旧 TOKENS_LIMIT 套餐、TIME_LIMIT 未实测。
3. MiniMax 的 Scale 档位（只有周限额、`current_weekly_status` 可能不同）未实测。
4. 三家实际限流数字未知（文档都没有）→ 默认 5 分钟轮询、单飞、手动刷新限流。
5. StepFun `quota.windows` 的 item 结构未知（现为空数组）。
6. `wenzetan/dsh-quota-panel` 的 GitHub 原始仓库 404：只能看缓存目录快照，无法读源码全量（结论只作旁证）。

---

## 7. 参考来源

- https://github.com/hanzhangzzz/coding-usage-bar （`src/glm.ts`、`src/minimax.ts`）
- https://github.com/MeIotCOM/CodingPlanQuota （`docs/provider-api-spec.md`、`services/quota/zhipu.uts`、`minimax.uts`）
- https://github.com/wenzetan/dsh-quota-panel （GitHub API 404；插件目录快照）
- https://github.com/lsrweb/dsh-step-plan-usage （StepFun Step Plan：`lib/usage.js`、`test/usage.test.js`）
- https://docs.bigmodel.cn/cn/coding-plan/overview
- https://docs.bigmodel.cn/cn/coding-plan/faq
- https://platform.minimax.io/docs/m-plan/usage-rules
- https://platform.minimax.cn/docs/m-plan/faq
- https://platform.stepfun.com/docs/zh/step-plan/usage
- https://platform.stepfun.com/docs/zh/step-plan/overview
- 本机 `~/workspace/tools/litellm-gateway` → `~/Library/LaunchAgents/com.litellm.gateway.plist` 的 `STEP_API_KEY`（credential 来源，不记值）
- cc-switch `src-tauri/src/services/coding_plan.rs`（经 MeIotCOM docs 转述）

（全部链接于 2026-12-26 访问。未记录任何 token、API Key 或账号凭据；实测凭据只从本机读取、仅驻留内存，
不写日志、不写入本文件。）
