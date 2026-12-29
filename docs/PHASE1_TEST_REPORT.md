# Phase 1 独立测试报告

日期：2026-12-26（Asia/Shanghai） · 环境：macOS，Python 3 标准库 urllib，读超时 20–30s。
所有请求均为只读 GET；凭据仅在内存中使用，未打印、未写入。

| # | 供应商 | 请求（省略凭据） | HTTP | 结果摘要 | 判定 |
|---|---|---|---|---|---|
| T1 | GLM | `GET https://open.bigmodel.cn/api/monitor/usage/quota/limit` + `Authorization: <key>` | 200 | `success:true`, `code:200`, 2×`CREDIT_LIMIT` | PASS |
| T2 | MiniMax | `GET https://api.minimax.cn/backend/account/token_plan/remains_percent` + `Bearer` | 200 | `base_resp.status_code:0`, general, 5h `"0%"`, weekly `"26%"`, status 1/1 | PASS |
| T3 | StepFun | `GET https://api.stepfun.com/step_plan/v1/usage` + `Bearer`（litellm-gateway plist 的 STEP_API_KEY） | 200 | `schema_version:1`, `plan.name:"Token-Max-月付"`, 1 bucket `total 20000000000` / `remaining 15454210043` / `used_percent 22.728949785` / `expires_at_ms 1800179139000` | PASS（12:37 补测） |
| T4 | GLM 负例 | 同上，错误 key | 200 | `{"code":1000,"msg":"身份验证失败。","success":false}` | 能映射 authenticationFailed |
| T5 | MiniMax 负例 | CN key 打 `api.minimax.io/.../remains_percent` | 200 | `base_resp.status_code:1016` | 区域隔离成立 |
| T6 | MiniMax 兼容 | `v1/token_plan/remains`、`v1/api/openplatform/coding_plan/remains`（同 CN key） | 200 | `current_interval_remaining_percent:99`、`current_weekly_remaining_percent:73` | fallback 可用（与 T2 有 1% 舍入差） |
| T7 | StepFun 负例 | `GET https://api.stepfun.com/step_plan/v1/usage`（**无 key**） | 401 | `{"error":{"message":"Incorrect API key provided","type":"invalid_api_key"}}` | 路由存在（前置探测） |

## T1 GLM 详细（2026-12-26 12:27:09 +08）

- `data.level = "pro"`
- `limits[0]`: `type=CREDIT_LIMIT, unit=3, number=5, usage=12000, currentValue=273, remaining=11726, percentage=2, nextResetTime=1798273720537` → 2026-12-26 16:28:40
- `limits[1]`: `type=CREDIT_LIMIT, unit=6, number=1, usage=60000, currentValue=6532, remaining=53467, percentage=10, nextResetTime=1798773676984` → 2027-01-01 11:21:16
- 两次连续采样 currentValue 269→273（数据实时）。
- 样例：`docs/phase1/glm-quota-response.sample.json`

## T2 MiniMax 详细（同上）

- `model_remains` 仅 1 项，`model_name="general"`
- `current_interval_used_percent="0%"`, `current_interval_status=1`, `end_time=1798276927004` → 2026-12-26 17:22:07
- `current_weekly_used_percent="26%"`, `current_weekly_status=1`, `weekly_end_time=1798689829175` → 2026-12-31 12:03:49
- 另实测 `current_interval_status`/`current_weekly_status` 均为 1（有该窗口）。
- 样例：`docs/phase1/minimax-m-plan-response.sample.json`

## T3 StepFun 详细（2026-12-26 12:37:06 +08 补测）

- 凭据来源：`~/workspace/tools/litellm-gateway` 的 launchd plist
  `~/Library/LaunchAgents/com.litellm.gateway.plist` → `EnvironmentVariables.STEP_API_KEY`
  （与 litellm-gateway `config.yaml` 的 `step-5` 路由同一个 key）。
- 结果：HTTP 200，`schema_version:1`，`scope:personal_account`，`plan.state:known`，`plan.family:token`，
  `plan.name:"Token-Max-月付"`，`plan.subscription.expires_at_ms:1800179139000` → 2027-01-17 17:45:39 +08。
- `quota.state:known`，`quota.allowed:true`，`quota.windows:[]`；`credit_buckets[0]`：`type:"subscription"`，
  `total:"20000000000"`, `remaining:"15454210043"`, `used_percent:22.728949785`, `resets_at_ms:null`,
  `expires_at_ms:1800179139000`。`observed_at_ms:1798259826910` → 2026-12-26 12:37:06。
- 校验：`used = 20,000,000,000 − 15,454,210,043 = 4,545,789,957`；`used/total = 22.728949785%` 一致；
  `remainingPercent = 77.271%`。
- 无 key 的 401（T7）与官方文档示例仅作前置/对照，不是判定依据。
- 样例：`docs/phase1/stepfun-step-plan-usage.sample.json`

## 复现

```bash
GLM_API_KEY=... MINIMAX_API_KEY=... STEPFUN_API_KEY=... python3 scripts/phase1_probe.py all
```
