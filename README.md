# CodingPlanMonitor

macOS 多供应商 Coding Plan 额度监控工具（GLM / MiniMax / StepFun）。

## 当前阶段：Phase 5 — 测试和发布（完成）

Phase 1–5 全部完成：技术验证 → core → macOS UI → Keychain / SQLite / 通知 → 测试与 `.app` 打包。

### 已完成模块（Swift Package，`swift build` 可编）

- `Models/` — 统一模型：`ProviderQuota` / `QuotaDimension` / `QuotaStatus`
- `Providers/` — `QuotaProvider` 协议 + `GLMProvider` / `MiniMaxProvider` / `StepProvider`（+ `HTTPClient`）
- `Services/` — `QuotaManager`（并发隔离/重试/阈值状态）+ `RefreshScheduler`（5 分钟周期）
- `Services/` — `KeychainService`（凭据存储）+ `NotificationService`（阈值告警/去重）
- `Storage/` — `QuotaDatabase`（SQLite）+ `QuotaRepository`（历史读写）
- `Views/` + `App/` — MenuBarExtra 菜单栏面板、Dashboard 卡片、设置、历史图占位
- `Tests/` — 51 个 Swift Testing 用例 / 12 个 suite（Provider fixture、错误路径、重试、调度、SQLite、通知、Keychain、App 生命周期、长时间运行）

```bash
cd CodingPlanMonitor
swift build
./scripts/run_tests.sh   # 本机只有 CommandLineTools，需显式加 Testing.framework 的搜索路径
```

- 调研报告（主文档）：[PROVIDER_API_RESEARCH.md](PROVIDER_API_RESEARCH.md)
- 技术方案：[docs/PHASE1_TECH_PLAN.md](docs/PHASE1_TECH_PLAN.md)
- Phase 2 实现说明：[docs/PHASE2_IMPLEMENTATION.md](docs/PHASE2_IMPLEMENTATION.md)
- Phase 3 UI 说明：[docs/PHASE3_UI.md](docs/PHASE3_UI.md)
- Phase 3 验收核对：[docs/PHASE3_ACCEPTANCE.md](docs/PHASE3_ACCEPTANCE.md)
- Phase 4 持久化和通知：[docs/PHASE4_PERSISTENCE_NOTIFICATIONS.md](docs/PHASE4_PERSISTENCE_NOTIFICATIONS.md)
- Phase 5 测试报告：[docs/PHASE5_TEST_REPORT.md](docs/PHASE5_TEST_REPORT.md)
- Phase 5 发布说明：[docs/PHASE5_RELEASE.md](docs/PHASE5_RELEASE.md)
- 最终验收：[docs/PHASE5_ACCEPTANCE.md](docs/PHASE5_ACCEPTANCE.md)
- 实测样例：[docs/phase1/](docs/phase1/)
- 复现脚本：[scripts/phase1_probe.py](scripts/phase1_probe.py)

## Phase 1 结论（一句话）

三家的 Coding Plan 额度均已用本机真实凭据实测通过（StepFun 的 key 来自 litellm-gateway 的 launchd plist，
2026-12-26 12:37 补测）。

## 可安装产物

- `dist/CodingPlanMonitor.app`
- `dist/CodingPlanMonitor-0.1.0-macos-arm64.zip`
- 重新生成：`./scripts/build_app.sh`
- 安装与启动教程：[docs/INSTALL.md](docs/INSTALL.md)
