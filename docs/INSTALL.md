# CodingPlanMonitor 安装与启动教程

版本 0.1.0 · 2026-12-26

## 0. 前置条件

| 项目 | 要求 |
|---|---|
| 系统 | macOS 14.0 (Sonoma) 或更高 |
| 芯片 | Apple Silicon (arm64) —— 当前构建只有 arm64 |
| 凭据 | GLM / MiniMax / StepFun 三家 API Key |
| 从源码构建 | 需要 Xcode Command Line Tools（`xcode-select --install`） |

## 1. 安装

### 方式 A：使用已打好的 zip（推荐）

```bash
cd ~/workspace/CodingPlanMonitor/dist
ditto -x -k CodingPlanMonitor-0.1.0-macos-arm64.zip /Applications
```

也可以在 Finder 里双击 zip，把 `CodingPlanMonitor.app` 拖进「应用程序」。

如果这个 zip 是从别处下载的（带 quarantine 标记），先去掉它，再启动：

```bash
xattr -dr com.apple.quarantine /Applications/CodingPlanMonitor.app
open /Applications/CodingPlanMonitor.app
```

本应用是 ad-hoc 签名、未 notarize 的。首次启动若被 Gatekeeper 拦截：
在「应用程序」里 **右键 → 打开 → 仍要打开**。

### 方式 B：从源码构建

```bash
cd ~/workspace/CodingPlanMonitor
./scripts/build_app.sh          # 产出 dist/CodingPlanMonitor.app 与 dist/*.zip
ditto -x -k dist/CodingPlanMonitor-0.1.0-macos-arm64.zip /Applications
```

## 2. 配置 API Key（首次启动前）

当前版本 Settings 里没有 API Key 输入框，Key 存在 macOS Keychain 里：

- service：`com.codingplanmonitor.credentials`
- account：`provider.glm.apiKey` / `provider.minimax.apiKey` / `provider.stepfun.apiKey`

用 `security` 命令写入（`-w` 放最后会交互式提示输入，Key 不进 shell 历史）：

```bash
security add-generic-password -U -s com.codingplanmonitor.credentials -a provider.glm.apiKey -w
security add-generic-password -U -s com.codingplanmonitor.credentials -a provider.minimax.apiKey -w
security add-generic-password -U -s com.codingplanmonitor.credentials -a provider.stepfun.apiKey -w
```

提示 `password data for new item:` 时粘贴对应 Key 回车即可（会要求输两遍）。

这三把 Key 在本机的来源（Phase 1 调研时用的同一份）：

- GLM：`~/.zcode/v2/config.json` → `provider.builtin:bigmodel.options.apiKey`
- MiniMax：钥匙串条目，service `minimax-mplan`
- StepFun：`~/Library/LaunchAgents/com.litellm.gateway.plist` → `EnvironmentVariables.STEP_API_KEY`

检查是否已配置（不会显示 Key 内容）：

```bash
for a in provider.glm.apiKey provider.minimax.apiKey provider.stepfun.apiKey; do
  security find-generic-password -s com.codingplanmonitor.credentials -a "$a" >/dev/null 2>&1 \
    && echo "已配置: $a" || echo "未配置: $a"
done
```

删除某一项：`security delete-generic-password -s com.codingplanmonitor.credentials -a provider.glm.apiKey`

**开发用回退**：Keychain 里没读到某个 provider 时，会再看环境变量
`GLM_API_KEY` / `MINIMAX_API_KEY` / `STEPFUN_API_KEY`。例如：

```bash
open --env GLM_API_KEY=... --env MINIMAX_API_KEY=... --env STEPFUN_API_KEY=... /Applications/CodingPlanMonitor.app
```

## 3. 启动

```bash
open /Applications/CodingPlanMonitor.app
```

启动后会发生：

1. 应用是 `LSUIElement`（无 Dock 图标、无主窗口），只在 **顶部菜单栏** 出现一个 `gauge` 图标。
2. 首次启动会请求 **通知权限** → 点「允许」。
3. 首次读取 Keychain 时，macOS 可能弹「CodingPlanMonitor 想访问钥匙串中的机密信息」→ 输入登录密码并点 **始终允许**
   （点拒绝会导致该 provider 显示不可用）。
4. 启动即触发一次全量刷新。

确认进程在跑：`pgrep -fl CodingPlanMonitor`

## 4. 使用

- 点击菜单栏 `gauge` 图标 → 弹出紧凑菜单：GLM / Step / MiniMax 各家额度块、上次刷新时间、
  「手动刷新」「打开 Dashboard」「设置」「退出」。
- **Dashboard**：每家一张卡片（Provider / Plan / Remaining / Used / Total / Usage /
  Reset Time / Last Updated / Status），下方是历史剩余比例图。
- **设置**：刷新间隔（默认 300 秒 / 5 分钟）、低额度阈值（默认 20%）、严重阈值（默认 10%）。
  也可以 `⌘,` 打开。
- 刷新时机：应用启动、定时（默认 5 分钟）、手动刷新、从休眠唤醒后。
- 数据文件：`~/Library/Application Support/CodingPlanMonitor/quota.sqlite3`
- 配置（UserDefaults domain）：`com.codingplanmonitor.app`

## 5. 卸载

```bash
osascript -e 'tell application "CodingPlanMonitor" to quit'
rm -rf /Applications/CodingPlanMonitor.app
rm -rf "$HOME/Library/Application Support/CodingPlanMonitor"
defaults delete com.codingplanmonitor.app
security delete-generic-password -s com.codingplanmonitor.credentials -a provider.glm.apiKey
security delete-generic-password -s com.codingplanmonitor.credentials -a provider.minimax.apiKey
security delete-generic-password -s com.codingplanmonitor.credentials -a provider.stepfun.apiKey
```

## 6. 常见问题

| 现象 | 处理 |
|---|---|
| 菜单栏找不到图标 | 菜单栏空间可能被占满；`pgrep -fl CodingPlanMonitor` 看是否在跑，或重新 `open` |
| 某家供应商不在列表里 | 该家 Key 没配置。按第 2 步写好 Key 后 **退出并重新打开 App** |
| 显示「查询失败 / 登录失效」 | 检查 Key 是否过期、网络是否正常；失败不会伪装成 0% |
| 「已损坏，无法打开」/ 无法验证开发者 | ad-hoc 签名未 notarize，见第 1 步的 `xattr` 或右键 → 打开 |
| 收不到系统通知 | 系统设置 → 通知 → Coding Plan Monitor 允许；确认阈值设置 |
| 被限流（429） | 自动重试 1 次后显示查询失败，等下一轮自动刷新；不要频繁手动刷新 |
