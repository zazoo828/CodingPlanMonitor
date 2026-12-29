# Phase 5 — 打包与发布

日期：2026-12-26

## 构建

```bash
cd CodingPlanMonitor
./scripts/build_app.sh
```

产出：

- `dist/CodingPlanMonitor.app` — 可安装的 macOS .app（菜单栏应用，`LSUIElement=true`）
- `dist/CodingPlanMonitor-0.1.0-macos-arm64.zip` — 分发 zip

`scripts/build_app.sh` 做：

1. `swift build -c release --product CodingPlanMonitor`
2. 组装 `CodingPlanMonitor.app/Contents/{Info.plist,MacOS/CodingPlanMonitor,Resources/AppIcon.icns}`
3. 临时 ad-hoc 签名：`codesign --force --deep --sign -`
4. `ditto -c -k --sequesterRsrc --keepParent` 打 zip

## 安装

```bash
unzip CodingPlanMonitor-0.1.0-macos-arm64.zip -d /Applications
open /Applications/CodingPlanMonitor.app
```

首次打开如遇 Gatekeeper（未 notarize），可右键 → 打开，或 `xattr -dr com.apple.quarantine /Applications/CodingPlanMonitor.app`。

## 结果核对

- `plutil -lint dist/CodingPlanMonitor.app/Contents/Info.plist` → OK
- `file .../Contents/MacOS/CodingPlanMonitor` → Mach-O 64-bit executable arm64
- `codesign --verify --deep --strict dist/CodingPlanMonitor.app` → valid
- `dist/CodingPlanMonitor.app` 进程启动 2s 存活（无 crash）
- 版本：`CFBundleShortVersionString 0.1.0`，bundle id `com.codingplanmonitor.app`

## 凭据（Keychain）说明

`ProviderCredentialStore` 使用 service `com.codingplanmonitor.credentials`，account 为：
`provider.glm.apiKey` / `provider.minimax.apiKey` / `provider.stepfun.apiKey`。

```bash
security add-generic-password -s com.codingplanmonitor.credentials \
  -a provider.glm.apiKey -w '<GLM API Key>'
```

`AppState.live()` 先读 Keychain，读不到才回退环境变量（dev fallback）。

## 已知限制

- 本机只有 CommandLineTools，无 Developer ID；只做 ad-hoc 签名，未 notarize。
- 仅构建 arm64；未做 universal binary。
- Settings 里没有 API Key 输入框（用上面 `security` 命令或 Phase 4 的 `ProviderCredentialStore` API）。
