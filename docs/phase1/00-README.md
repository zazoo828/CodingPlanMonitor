# Phase 1 实测样例

本目录保存 `PROVIDER_API_RESEARCH.md` 引用的响应样例。

| 文件 | 来源 | 说明 |
|---|---|---|
| `glm-quota-response.sample.json` | 2026-12-26 12:27:09 +08 实测 | 智谱 GLM `GET /api/monitor/usage/quota/limit` 的真实响应（已脱敏，无凭据） |
| `minimax-m-plan-response.sample.json` | 2026-12-26 12:27:09 +08 实测 | MiniMax M Plan `GET /backend/account/token_plan/remains_percent` 的真实响应 |
| `stepfun-step-plan-usage.sample.json` | 2026-12-26 12:37:06 +08 实测 | StepFun `GET /step_plan/v1/usage` 的真实响应（account/subscription id 已替换 `<REDACTED>`） |
| `stepfun-step-plan-usage.official-example.json` | StepFun 官方文档示例 | 官方文档原样示例（非实测），用于字段对照 |
| `stepfun-unauthorized.sample.json` | 2026-12-26 无 key 探测 | StepFun `GET /step_plan/v1/usage` 无 Authorization 时的 401 响应，仅证明路由存在 |

所有样例都不包含 token、API Key 或可识别到个人的账号信息。
数值是 2026-12-26 的快照，会随时间变化。
